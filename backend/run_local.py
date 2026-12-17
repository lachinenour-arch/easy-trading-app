import os,sys,secrets
from pathlib import Path
os.environ['EASY_TRADE_TOKEN']=secrets.token_urlsafe(32)
import server,uvicorn
from fastapi.responses import Response, RedirectResponse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from fastapi.staticfiles import StaticFiles

origin='http://127.0.0.1:8740'
web=Path(sys.argv[1]).resolve(strict=True)
# Keep TradingView scripts on an independent origin without access to chat.
class Chart(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path!='/egypt.html':
            self.send_error(404)
            return
        content=(web/'assets/assets/egypt.html').read_bytes()
        self.send_response(200)
        self.send_header('Content-Type','text/html; charset=utf-8')
        self.send_header('Content-Length',str(len(content)))
        self.send_header('Content-Security-Policy',"frame-ancestors "+origin)
        self.end_headers()
        self.wfile.write(content)

chart=ThreadingHTTPServer(('127.0.0.1',0),Chart)
Thread(target=chart.serve_forever,daemon=True).start()
app=server.app
app.user_middleware.clear()
@app.middleware("http")
async def local(request,call_next):
    if request.headers.get("host")!='127.0.0.1:8740' or request.headers.get("origin",origin)!=origin:
        return Response(status_code=403)
    if request.url.path.startswith('/api/') or request.url.path=='/health':
        if request.headers.get('sec-fetch-site')!='same-origin' or (request.method=='POST' and request.headers.get('origin')!=origin):
            return Response(status_code=403)
        request.scope['headers']=[(k,v) for k,v in request.scope['headers'] if k!=b'authorization']+[(b'authorization',('Bearer '+server.API_TOKEN).encode())]
        if hasattr(request,'_headers'): del request._headers
    if request.url.path=='/assets/assets/egypt.html':
        return RedirectResponse(f'http://127.0.0.1:{chart.server_port}/egypt.html')
    result=await call_next(request)
    result.headers['X-Frame-Options']='DENY'
    return result
app.mount('/',StaticFiles(directory=web,html=True))
uvicorn.run(app,host='127.0.0.1',port=8740,access_log=False,proxy_headers=False)
