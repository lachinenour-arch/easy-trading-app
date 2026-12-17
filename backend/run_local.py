import os,sys,secrets
from pathlib import Path
os.environ['EASY_TRADE_TOKEN']=secrets.token_urlsafe(32)
import server,uvicorn
from fastapi.responses import Response
from fastapi.staticfiles import StaticFiles

origin='http://127.0.0.1:8740'
web=Path(sys.argv[1]).resolve(strict=True)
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
    result=await call_next(request)
    if request.url.path.endswith('egypt.html'):
        result.headers['Content-Security-Policy']='sandbox allow-scripts allow-popups allow-popups-to-escape-sandbox allow-forms'
    else: result.headers['X-Frame-Options']='DENY'
    return result
app.mount('/',StaticFiles(directory=web,html=True))
uvicorn.run(app,host='127.0.0.1',port=8740,access_log=False,proxy_headers=False)
