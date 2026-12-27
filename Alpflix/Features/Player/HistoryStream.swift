import Foundation

/// Uzak videonun bellekteki parçaları (3.39). VLC'nin kendi tamponu dolunca oynanmış kısmı atıyor; 10 sn geri
/// alınca aynı yer yeniden iniyor ve ses birkaç saniye susuyordu. Burada oynanan yerin gerisi de tutulur.
struct StreamBuffer {
    static let chunk = 256 * 1024
    /// Tek istekte istenen en çok veri; oynatma yerinin yakınındaki eksik hemen, uzağı bu kadar yer açılınca istenir.
    static let request = 16 * 1024 * 1024

    let back: Int
    let ahead: Int
    /// Oynatıcının okuduğu yer.
    var position = 0
    /// Dosyanın boyu; ilk yanıta kadar bilinmez.
    var total: Int?
    private(set) var chunks: [Int: Data] = [:]

    init(back: Int, ahead: Int) {
        self.back = back
        self.ahead = ahead
    }

    var storedBytes: Int { chunks.values.reduce(0) { $0 + $1.count } }

    private func size(of index: Int) -> Int {
        guard let total else { return Self.chunk }
        return min(Self.chunk, total - index * Self.chunk)
    }

    private func isFull(_ index: Int) -> Bool {
        guard let data = chunks[index] else { return false }
        return data.count >= size(of: index)
    }

    /// `position`'dan en çok `max` bayt (parça sınırında kısalabilir); veri yoksa nil.
    func available(max: Int) -> Data? {
        let index = position / Self.chunk
        let offset = position - index * Self.chunk
        guard let data = chunks[index], data.count > offset else { return nil }
        return data.dropFirst(offset).prefix(max)
    }

    /// İnen veriyi yerine ekler. Parçalar baştan sona dolar; zaten duran kısım atlanır.
    mutating func append(_ data: Data, at start: Int) {
        var rest = data[...]
        var offset = start
        while !rest.isEmpty {
            let index = offset / Self.chunk
            let inChunk = offset - index * Self.chunk
            let take = min(rest.count, Self.chunk - inChunk)
            let held = chunks[index]?.count ?? 0
            if inChunk <= held && inChunk + take > held {
                chunks[index, default: Data()].append(contentsOf: rest.dropFirst(held - inChunk).prefix(take - (held - inChunk)))
            }
            rest = rest.dropFirst(take)
            offset += take
        }
        evict()
    }

    /// Sınır aşılınca oynanan yere (payına göre) en uzak parça atılır.
    private mutating func evict() {
        let current = position / Self.chunk
        func distance(_ index: Int) -> Double {
            index < current ? Double(current - index) / Double(back) : Double(index - current) / Double(ahead)
        }
        while chunks.count * Self.chunk > back + ahead, let far = chunks.keys.max(by: { distance($0) < distance($1) }) {
            chunks[far] = nil
        }
    }

    /// `from`'dan `limit`'e kadar ilk eksik bayt.
    func firstMissing(from: Int, limit: Int) -> Int? {
        var index = from / Self.chunk
        while index * Self.chunk < min(limit, total ?? .max) {
            if !isFull(index) { return index * Self.chunk + (chunks[index]?.count ?? 0) }
            index += 1
        }
        return nil
    }

    /// Sıradaki istek; şimdilik gerek yoksa nil.
    func nextRange() -> Range<Int>? {
        guard let missing = firstMissing(from: position, limit: position + ahead) else { return nil }
        if missing - position > Self.request && missing > position + ahead - Self.request { return nil }
        let first = missing / Self.chunk
        var end = first * Self.chunk + Self.request
        var index = first + 1
        while index * Self.chunk < end {
            if isFull(index) { end = index * Self.chunk }
            index += 1
        }
        return missing..<min(end, total ?? .max)
    }
}

/// Videoyu aralıklarla indirip `StreamBuffer`'a koyar; VLC kendi iş parçacığından okur (`read` veri gelene dek bekler).
/// Adres eklenti anahtarı içerebilir: log'a ve hata metnine yazılmaz.
final class HistoryLoader: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let url: URL
    private let lock = NSCondition()
    private var buffer: StreamBuffer
    private var session: URLSession!
    private var task: URLSessionDataTask?
    private var next = 0
    private var end = 0
    /// Yönlendirmeden sonraki adres (her istekte eklentiye yeniden sorulmaz).
    private var resolved: URL?
    private var failures = 0
    private var retryAt = Date.distantPast
    private var cancelled = false
    private var gaveUp = false
    private var requests = 0

    /// Aranan veri bu kadar yakındaysa süren istek beklenir, yenisi açılmaz.
    private static let near = 1024 * 1024
    private static let maxFailures = 5

    init(url: URL, back: Int, ahead: Int, configuration: URLSessionConfiguration = .ephemeral) {
        self.url = url
        buffer = StreamBuffer(back: back, ahead: ahead)
        super.init()
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 20
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
    }

    /// Sunucu aralıklı indirmeyi desteklemiyor ya da art arda yanıt vermedi: adres VLC'ye doğrudan verilmeli.
    var failed: Bool { lock.withLock { gaveUp } }
    /// Açılan istek sayısı (testler için).
    var requestCount: Int { lock.withLock { requests } }

    /// Bekleyen okumayı bırakır ve indirmeyi durdurur. Oynatıcı durdurulmadan önce çağrılır (yoksa VLC okumayı bekler).
    func cancel() {
        lock.withLock {
            cancelled = true
            task = nil
            lock.broadcast()
        }
        session.invalidateAndCancel()
    }

    func seek(to offset: Int) {
        lock.withLock { buffer.position = max(0, offset) }
    }

    /// Okunan bayt sayısı; dosya sonunda 0, kapatıldıysa ya da indirilemiyorsa -1.
    func read(into target: UnsafeMutablePointer<UInt8>, max: Int) -> Int {
        lock.lock()
        defer { lock.unlock() }
        while true {
            if cancelled || gaveUp { return -1 }
            if let total = buffer.total, buffer.position >= total { return 0 }
            if let data = buffer.available(max: max) {
                data.copyBytes(to: target, count: data.count)
                buffer.position += data.count
                if task == nil { startNext() }
                return data.count
            }
            fetchMissing()
            _ = lock.wait(until: Date().addingTimeInterval(0.25))
        }
    }

    // MARK: İstekler (kilit altında çağrılır)

    private func fetchMissing() {
        guard let missing = buffer.firstMissing(from: buffer.position, limit: buffer.position + 1) else { return }
        if task != nil, next <= missing, missing < end, missing - next <= Self.near { return }
        startNext()
    }

    private func startNext() {
        guard !cancelled, !gaveUp, Date() >= retryAt, let range = buffer.nextRange() else { return }
        task?.cancel()
        var request = URLRequest(url: resolved ?? url)
        request.setValue("bytes=\(range.lowerBound)-\(range.upperBound - 1)", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        request.setValue("VLC/3.0.21 LibVLC/3.0.21", forHTTPHeaderField: "User-Agent")
        next = range.lowerBound
        end = range.upperBound
        requests += 1
        let new = session.dataTask(with: request)
        task = new
        new.resume()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let accepted: Bool = lock.withLock {
            guard dataTask === task else { return false }
            let http = response as? HTTPURLResponse
            let total = VideoHash.total(contentRange: http?.value(forHTTPHeaderField: "Content-Range"))
            if http?.statusCode == 206, let total {
                buffer.total = Int(total)
                resolved = response.url
                return true
            }
            // 200: aralık desteği yok. Eskiyen yönlendirme ya da geçici hata yeniden denenir.
            if http?.statusCode == 200 { gaveUp = true }
            return false
        }
        completionHandler(accepted ? .allow : .cancel)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.withLock {
            guard dataTask === task else { return }
            buffer.append(data, at: next)
            next += data.count
            failures = 0
            lock.broadcast()
        }
    }

    func urlSession(_ session: URLSession, task finished: URLSessionTask, didCompleteWithError error: Error?) {
        lock.withLock {
            guard finished === task else { return }
            task = nil
            if error != nil {
                failures += 1
                resolved = nil
                retryAt = Date().addingTimeInterval(0.3 * Double(failures))
                if failures >= Self.maxFailures { gaveUp = true }
            } else {
                startNext()
            }
            lock.broadcast()
        }
    }
}

/// `HistoryLoader`'ı VLC'ye veren akış (`VLCMedia(stream:)`; sarma `fileCurrentOffsetKey` ile gelir).
final class HistoryStream: InputStream {
    let loader: HistoryLoader
    private var status: Stream.Status = .notOpen

    init(loader: HistoryLoader) {
        self.loader = loader
        super.init(data: Data())
    }

    /// Yalnız MKV: VLC akışın boyunu bilmiyor; MKV bununla da doğru sarıyor, diğer biçimler adresten açılır.
    static func supports(url: URL, filename: String?) -> Bool {
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return false }
        let names = [url.path, filename ?? ""]
        return names.contains { $0.lowercased().hasSuffix(".mkv") }
    }

    override var streamStatus: Stream.Status { status }
    override var streamError: Error? { nil }
    override var hasBytesAvailable: Bool { status == .open }
    override func open() { status = .open }

    override func close() {
        status = .closed
        loader.cancel()
    }

    override func read(_ buffer: UnsafeMutablePointer<UInt8>, maxLength len: Int) -> Int {
        loader.read(into: buffer, max: len)
    }

    override func getBuffer(_ buffer: UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>, length len: UnsafeMutablePointer<Int>) -> Bool { false }

    override func property(forKey key: Stream.PropertyKey) -> Any? { nil }

    override func setProperty(_ property: Any?, forKey key: Stream.PropertyKey) -> Bool {
        guard key == .fileCurrentOffsetKey, let offset = (property as? NSNumber)?.intValue else { return false }
        loader.seek(to: offset)
        return true
    }

    override func schedule(in aRunLoop: RunLoop, forMode mode: RunLoop.Mode) {}
    override func remove(from aRunLoop: RunLoop, forMode mode: RunLoop.Mode) {}
}
