"""Servidor local con Range para probar las descargas del menú. Uso: servidor.py <carpeta> <puerto> [cortar]
«cortar»: la segunda parte se corta a la mitad la primera vez (como un corte de red)."""
import http.server, os, re, sys, time
D, P, C = sys.argv[1], int(sys.argv[2]), len(sys.argv) > 3; cortes = [1 if C else 0]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s, *a): print(s.path, s.headers.get("Range"), flush=True)
    def do_GET(s):
        f = os.path.join(D, os.path.basename(s.path)); s.log_message()
        if not os.path.exists(f): s.send_error(404); return
        n = os.path.getsize(f); r = re.match(r"bytes=(\d+)-(\d+)", s.headers.get("Range") or ""); a, b = (int(r[1]), min(int(r[2]), n - 1)) if r else (0, n - 1)
        s.send_response(206 if r else 200); s.send_header("Content-Length", str(b - a + 1))
        if r: s.send_header("Content-Range", "bytes %d-%d/%d" % (a, b, n))
        s.end_headers(); q = open(f, "rb"); q.seek(a); left = b - a + 1
        while left > 0:
            if cortes[0] and a > 0 and left < (b - a + 1) / 2: cortes[0] = 0; print("CORTE", flush=True); s.connection.close(); return
            d = q.read(min(left, 1 << 20)); s.wfile.write(d); left -= len(d)
http.server.ThreadingHTTPServer(("127.0.0.1", P), H).serve_forever()
