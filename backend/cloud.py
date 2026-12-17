"""Render entry point. Serve the checked web release and protect private APIs."""
from pathlib import Path
from secrets import compare_digest
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import hashlib

from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
import server

app = server.app
app.user_middleware.clear()  # Same-origin web client. Native apps use bearer auth.
archive = Path(__file__).with_name("site-1.4.1.zip")
if hashlib.sha256(archive.read_bytes()).hexdigest() != "3bdd9978b05d2b6463743da56896aee7be4b0003f5673e091e57c9707ffb5f94":
    raise RuntimeError("Unexpected web release")
site = TemporaryDirectory()
with ZipFile(archive) as build:
    build.extractall(site.name)


@app.middleware("http")
async def require_access(request, call_next):
    if request.url.path.startswith("/api/") or request.url.path == "/health":
        token = server.API_TOKEN
        supplied = request.headers.get("authorization", "")
        if (len(token) < 24 or token == server.GEMINI_API_KEY or
                not compare_digest(supplied.encode(), ("Bearer " + token).encode())):
            return JSONResponse({"detail": "Set the app access token in Settings."}, 401)
    result = await call_next(request)
    result.headers["X-Frame-Options"] = "SAMEORIGIN"
    result.headers["X-Content-Type-Options"] = "nosniff"
    result.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
    if request.url.path.startswith("/api/"):
        result.headers["Cache-Control"] = "no-store"
    return result


@app.get("/ready")
async def ready():
    return {"status": "ok"}


app.mount("/", StaticFiles(directory=site.name, html=True))
