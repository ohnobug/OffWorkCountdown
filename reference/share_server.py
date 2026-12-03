"""LAN demo; no authentication or TLS. Use only trusted private networks."""
import argparse, http.server, pathlib, urllib.parse, html, os, shutil
p=argparse.ArgumentParser();p.add_argument('directory');p.add_argument('port',type=int);p.add_argument('--receive',action='store_true');a=p.parse_args();root=pathlib.Path(a.directory).resolve(strict=True)
class Handler(http.server.BaseHTTPRequestHandler):
 def do_GET(self):
  try:
   path=(root/urllib.parse.unquote(urllib.parse.urlsplit(self.path).path).lstrip('/')).resolve();path.relative_to(root)
   if path.is_dir():
    rows=[]
    for f in sorted(path.iterdir()):
     if f.is_symlink():continue
     rows.append('<li><a href="/'+urllib.parse.quote(f.relative_to(root).as_posix())+'">'+html.escape(f.name)+'</a></li>')
    upload='''<input type=file id=f><button onclick="let x=document.getElementById('f').files[0];if(x)fetch('/upload/'+encodeURIComponent(x.name),{method:'PUT',body:x}).then(r=>alert(r.status))">上传</button>''' if a.receive else ''
    data=('<meta charset=utf-8><h2>文件共享</h2>'+upload+'<ul>'+''.join(rows)+'</ul>').encode();self.send_response(200);self.send_header('Content-Type','text/html; charset=utf-8');self.end_headers();self.wfile.write(data)
   elif path.is_file():
    with path.open('rb') as f:
     self.send_response(200);self.send_header('Content-Type','application/octet-stream');self.send_header('Content-Disposition',"attachment; filename*=UTF-8''"+urllib.parse.quote(path.name));self.send_header('Content-Length',str(path.stat().st_size));self.end_headers();shutil.copyfileobj(f,self.wfile)
   else:self.send_error(404)
  except (ValueError,OSError):self.send_error(403)
 def do_PUT(self):
  if not a.receive:self.send_error(403);return
  name=urllib.parse.unquote(self.path.removeprefix('/upload/')); n=int(self.headers.get('Content-Length','0'))
  if not self.path.startswith('/upload/') or not name or any(c in name for c in '/\\:') or name in ('.','..') or n<0 or n>100*1024*1024:self.send_error(400);return
  try:
   with (root/name).open('xb') as f:
    while n:
     b=self.rfile.read(min(n,65536));
     if not b:raise OSError('incomplete')
     f.write(b);n-=len(b)
   self.send_response(201);self.end_headers()
  except OSError:self.send_error(409)
http.server.ThreadingHTTPServer(('0.0.0.0',a.port),Handler).serve_forever()
