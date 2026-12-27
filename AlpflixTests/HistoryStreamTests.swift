import Foundation
import Testing
@testable import Alpflix

/// Geçmişi de tutan akış tamponu (3.39).
struct StreamBufferTests {
    private let chunk = StreamBuffer.chunk
    private let mb = 1024 * 1024

    @Test func eklenenVeriAyniSiraylaOkunur() {
        var buffer = StreamBuffer(back: 8 * mb, ahead: 8 * mb)
        let data = Data((0..<(chunk * 2 + 100)).map { UInt8(truncatingIfNeeded: $0 / 7) })
        buffer.append(data.prefix(1_000), at: 0)
        buffer.append(data.dropFirst(500), at: 500)
        var read = Data()
        while let part = buffer.available(max: 70_000) {
            read.append(part)
            buffer.position += part.count
        }
        #expect(read == data)
    }

    @Test func oynananKisimGeriAlincaDurur() {
        var buffer = StreamBuffer(back: 20 * mb, ahead: 40 * mb)
        buffer.total = 500 * mb
        // Oynatma 100 MB ilerler; ileri pay hep dolu (istekler bu payı aşmaz).
        for at in stride(from: 0, to: 140 * mb, by: mb) {
            buffer.position = max(0, at - 39 * mb)
            buffer.append(Data(count: mb), at: at)
        }
        #expect(buffer.storedBytes <= 60 * mb)
        let played = buffer.position
        buffer.position = played - 15 * mb
        #expect(buffer.firstMissing(from: buffer.position, limit: played + 30 * mb) == nil)
    }

    @Test func siradakiIstek() {
        var buffer = StreamBuffer(back: 20 * mb, ahead: 40 * mb)
        #expect(buffer.nextRange() == 0..<StreamBuffer.request)
        buffer.total = 100 * mb
        buffer.append(Data(count: 1_000), at: 0)
        #expect(buffer.nextRange() == 1_000..<StreamBuffer.request)
        // Zaten duran parçaya gelince istek orada biter.
        buffer.append(Data(count: chunk), at: 4 * chunk)
        #expect(buffer.nextRange() == 1_000..<(4 * chunk))
        // İleri pay dolunca yer açılana kadar istek yok.
        buffer.append(Data(count: 30 * mb), at: 0)
        #expect(buffer.nextRange() == nil)
        // Dosya sonunda biter.
        buffer.position = 99 * mb
        #expect(buffer.nextRange() == (99 * mb)..<(100 * mb))
    }

    @Test func yalnizUzakMkv() {
        let mkv = URL(string: "https://ornek.com/a/Film.MKV?x=1")!
        #expect(HistoryStream.supports(url: mkv, filename: nil))
        #expect(HistoryStream.supports(url: URL(string: "https://ornek.com/a")!, filename: "Film.mkv"))
        #expect(!HistoryStream.supports(url: URL(string: "https://ornek.com/a.ts")!, filename: nil))
        #expect(!HistoryStream.supports(url: URL(fileURLWithPath: "/a.mkv"), filename: nil))
    }
}

/// Sahte sunucu: `https://aralik.test` aralık verir, `https://duz.test` hep bütün dosyayı.
private final class RangeServer: URLProtocol {
    static let file = Data((0..<3_000_000).map { UInt8(truncatingIfNeeded: ($0 &* 31) >> 3) })

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let client else { return }
        let bounds = (request.value(forHTTPHeaderField: "Range") ?? "").dropFirst(6).split(separator: "-").compactMap { Int($0) }
        let ranged = url.host == "aralik.test" && bounds.count == 2
        let from = ranged ? bounds[0] : 0
        let to = ranged ? min(bounds[1] + 1, Self.file.count) : Self.file.count
        let headers = ranged ? ["Content-Range": "bytes \(from)-\(to - 1)/\(Self.file.count)"] : [:]
        client.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: ranged ? 206 : 200, httpVersion: "HTTP/1.1", headerFields: headers)!, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: Self.file.subdata(in: from..<to))
        client.urlProtocolDidFinishLoading(self)
    }
}

struct HistoryStreamTests {
    private func stream(_ host: String) -> HistoryStream {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RangeServer.self]
        let mb = 1024 * 1024
        return HistoryStream(loader: HistoryLoader(url: URL(string: "https://\(host)/film.mkv")!, back: 8 * mb, ahead: 32 * mb, configuration: configuration))
    }

    private func read(_ stream: HistoryStream, count: Int) -> Data {
        var data = Data()
        var bytes = [UInt8](repeating: 0, count: 65_536)
        while data.count < count {
            let n = stream.read(&bytes, maxLength: min(bytes.count, count - data.count))
            guard n > 0 else { break }
            data.append(contentsOf: bytes.prefix(n))
        }
        return data
    }

    @Test func okurSararVeGeriAlincaIstekAcmaz() {
        let stream = stream("aralik.test")
        stream.open()
        #expect(stream.streamStatus == .open)
        #expect(read(stream, count: 4_000_000) == RangeServer.file)
        let requests = stream.loader.requestCount
        #expect(stream.setProperty(NSNumber(value: 1_234_567), forKey: .fileCurrentOffsetKey))
        #expect(read(stream, count: 500_000) == RangeServer.file.subdata(in: 1_234_567..<1_734_567))
        #expect(stream.loader.requestCount == requests)
        stream.close()
        #expect(stream.streamStatus == .closed)
        #expect(read(stream, count: 10).isEmpty)
    }

    @Test func aralikVermeyenSunucuBildirilir() {
        let stream = stream("duz.test")
        stream.open()
        #expect(read(stream, count: 10).isEmpty)
        #expect(stream.loader.failed)
        stream.close()
    }
}
