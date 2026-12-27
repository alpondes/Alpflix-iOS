"""Simülatör denetimi: bu klasördeki örnek videoyu aralıklı (Range) indirmeyle verir. Kullanım: aralik-sunucusu.py <kapı>"""
import http.server, os, re, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        path = "." + self.path.split("?")[0]
        wanted = re.match(r"bytes=(\d+)-(\d*)$", self.headers.get("Range") or "")
        # "?duz": aralık desteklemeyen sunucu gibi davranır.
        if not wanted or not os.path.isfile(path) or "duz" in self.path:
            return super().do_GET()
        size = os.path.getsize(path)
        start = int(wanted[1])
        end = min(int(wanted[2]) + 1 if wanted[2] else size, size)
        if start >= size:
            self.send_error(416)
            return
        self.send_response(206)
        self.send_header("Content-Type", "video/x-matroska")
        self.send_header("Content-Range", f"bytes {start}-{end - 1}/{size}")
        self.send_header("Content-Length", str(end - start))
        self.end_headers()
        with open(path, "rb") as file:
            file.seek(start)
            self.wfile.write(file.read(end - start))


http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
