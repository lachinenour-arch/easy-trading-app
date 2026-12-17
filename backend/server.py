"""Easy Trade Backend Proxy & Vision Bridge.

Run on your PC so your phone can reach it over Wi-Fi:
    uvicorn server:app --host 0.0.0.0 --port 8000

Environment variables:
    CPP_ENGINE_URL  (default: http://127.0.0.1:8080)
    GEMINI_API_KEY  (optional: enables live chart screenshot analysis)
    GEMINI_MODEL    (default: gemini-2.5-flash)
    EASY_TRADE_TOKEN (optional: Bearer token guard)
"""
from __future__ import annotations

import base64
import os
from typing import Any

import httpx
from fastapi import FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from typing import Literal
from assistant_logic import engine_payload, chat_payload

CPP_ENGINE_URL = os.getenv("CPP_ENGINE_URL", "http://127.0.0.1:8080").rstrip("/")
GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.5-flash").strip()
API_TOKEN = os.getenv("EASY_TRADE_TOKEN", "").strip()

app = FastAPI(title="Easy Trade API Proxy", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def _check_auth(authorization: str | None) -> None:
    if not API_TOKEN:
        return
    if authorization != f"Bearer {API_TOKEN}":
        raise HTTPException(status_code=401, detail="Unauthorized")


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


class FeeRequest(BaseModel):
    order_value: float
    is_t0: bool = False
    brokerage_waived: bool = False
    transactions: int = 1


def compute_egx_fees(req: FeeRequest) -> dict[str, Any]:
    val = max(0.0, req.order_value)
    tx_count = max(1, req.transactions)
    fixed = 0.0 if (req.brokerage_waived or val == 0) else 2.0
    var = 0.0 if req.brokerage_waived else val * 0.001
    egx = _clamp(val * 0.0001, 0.0, 5000.0)
    mcdr = _clamp(val * 0.0001, 0.0, 5000.0)
    fra = 0.0 if val == 0 else _clamp((val / tx_count) * 0.00005, 1.0, 250.0) * tx_count
    risk_ins = _clamp(val * 0.00005, 0.0, 5000.0)
    stamp_upfront = val * 0.0005
    stamp_final = val * 0.00025 if req.is_t0 else stamp_upfront
    brokerage = fixed + var
    third_party = egx + mcdr + fra + risk_ins + stamp_final
    return {
        "order_value": round(val, 2),
        "brokerage_fixed": round(fixed, 2),
        "brokerage_variable": round(var, 2),
        "brokerage_total": round(brokerage, 2),
        "egx_fee": round(egx, 2),
        "mcdr_fee": round(mcdr, 2),
        "fra_fee": round(fra, 2),
        "risk_insurance": round(risk_ins, 2),
        "stamp_duty_final": round(stamp_final, 2),
        "stamp_duty_upfront_buy": round(stamp_upfront, 2),
        "t0_refund_estimate": round(stamp_upfront - stamp_final, 2),
        "third_party_total": round(third_party, 2),
        "total_fee": round(brokerage + third_party, 2),
    }


SANDBOX_POSITIONS = [
    {
        "id": "demo-comi",
        "symbol": "COMI",
        "name": "Commercial Intl Bank",
        "shares": 120,
        "entryPrice": 92.40,
        "currentPrice": 95.80,
        "stopLoss": 89.50,
        "takeProfit": 101.00,
        "settlement": "T1/T2",
    },
    {
        "id": "demo-tmgh",
        "symbol": "TMGH",
        "name": "Talaat Moustafa Group",
        "shares": 250,
        "entryPrice": 54.10,
        "currentPrice": 56.30,
        "stopLoss": 51.80,
        "takeProfit": 61.00,
        "settlement": "T1/T2",
    },
]

SANDBOX_SCANS = [
    {
        "symbol": "COMI",
        "name": "Commercial Intl Bank",
        "setupType": "ORB",
        "bias": "LONG",
        "price": 95.80,
        "entry": 96.00,
        "stopLoss": 93.40,
        "target": 102.50,
        "confidence": 86,
        "note": "Sandbox sample: opening-range breakout above prior high.",
    },
    {
        "symbol": "ABUK",
        "name": "Abu Qir Fertilizers",
        "setupType": "VWAP",
        "bias": "LONG",
        "price": 59.40,
        "entry": 59.50,
        "stopLoss": 57.60,
        "target": 64.20,
        "confidence": 81,
        "note": "Sandbox sample: VWAP reclaim pullback.",
    },
]


@app.get("/health")
async def health(authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    cpp_ok = False
    try:
        async with httpx.AsyncClient(timeout=1.5) as client:
            r = await client.get(f"{CPP_ENGINE_URL}/health")
            cpp_ok = r.status_code == 200
    except Exception:
        cpp_ok = False
    return {
        "status": "ok",
        "app": "Easy Trade",
        "cpp_engine_url": CPP_ENGINE_URL,
        "cpp_engine_online": cpp_ok,
        "vision_configured": bool(GEMINI_API_KEY),
    }


@app.post("/api/fees/egx")
async def fees_egx(req: FeeRequest, authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    return compute_egx_fees(req)


@app.get("/api/positions")
async def get_positions(authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    try:
        async with httpx.AsyncClient(timeout=2.5) as client:
            r = await client.get(f"{CPP_ENGINE_URL}/api/positions")
            if r.status_code == 200:
                return engine_payload(r.json(), "positions")
    except Exception:
        pass
    return {"source": "sandbox", "positions": SANDBOX_POSITIONS}


@app.get("/api/scan")
async def get_scans(authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    try:
        async with httpx.AsyncClient(timeout=2.5) as client:
            r = await client.get(f"{CPP_ENGINE_URL}/api/scan")
            if r.status_code == 200:
                return engine_payload(r.json(), "setups")
    except Exception:
        pass
    return {"source": "sandbox", "setups": SANDBOX_SCANS}


@app.post("/api/vision/analyze")
async def analyze_vision(
    image: UploadFile = File(...),
    timeframe: str = Form("15m"),
    notes: str = Form(""),
    authorization: str | None = Header(default=None),
):
    _check_auth(authorization)
    raw = await image.read()
    if raw.startswith(b"\xff\xd8\xff"):
        mime = "image/jpeg"
    elif raw.startswith(b"\x89PNG\r\n\x1a\n"):
        mime = "image/png"
    elif raw.startswith(b"RIFF") and raw[8:12] == b"WEBP":
        mime = "image/webp"
    else:
        raise HTTPException(415, "Choose a PNG, JPEG or WebP chart")
    if not GEMINI_API_KEY:
        return {
            "source": "unconfigured",
            "summary": (
                f"Screenshot received ({len(raw):,} bytes, timeframe {timeframe}). "
                "Set GEMINI_API_KEY in your environment before launching uvicorn to enable live chart analysis."
            ),
        }

    prompt = (
        f"Analyze this {timeframe} trading chart screenshot using Smart Money Concepts (SMC) "
        f"and practical risk management. Identify market structure (BOS/CHoCH), key liquidity levels, "
        f"fair value gaps (FVG), order blocks, and outline a concise trade idea with invalidation stop-loss "
        f"and take-profit zones (noting assumptions where exact prices aren't legible). Extra context: {notes}"
    )
    payload = {
        "contents": [
            {
                "parts": [
                    {"text": prompt},
                    {
                        "inline_data": {
                            "mime_type": mime,
                            "data": base64.b64encode(raw).decode("ascii"),
                        }
                    },
                ]
            }
        ]
    }
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{GEMINI_MODEL}:generateContent"
    async with httpx.AsyncClient(timeout=30.0) as client:
        r = await client.post(url, headers={"x-goog-api-key": GEMINI_API_KEY}, json=payload)
        if r.status_code != 200:
            raise HTTPException(status_code=r.status_code, detail="Chart provider unavailable")
        data = r.json()
        text = (
            data.get("candidates", [{}])[0]
            .get("content", {})
            .get("parts", [{}])[0]
            .get("text", "No text returned.")
        )
        return {"source": "gemini", "model": GEMINI_MODEL, "summary": text}


class Turn(BaseModel):
    role: Literal["user", "model"]
    text: str = Field(min_length=1, max_length=16000)


class ChatRequest(BaseModel):
    question: str = Field(min_length=1, max_length=1500)
    summary: str = Field(default="", max_length=32000)
    history: list[Turn] = Field(default_factory=list, max_length=12)


@app.post("/api/chat")
async def chat(req: ChatRequest, authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    if not GEMINI_API_KEY:
        raise HTTPException(503, "Chat is not configured")
    if not req.question.strip():
        raise HTTPException(422, "Enter a question")
    payload = chat_payload(req.question, req.summary, req.history)
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{GEMINI_MODEL}:generateContent"
    try:
        async with httpx.AsyncClient(timeout=35) as client:
            response = await client.post(url, headers={"x-goog-api-key": GEMINI_API_KEY}, json=payload)
            response.raise_for_status()
            parts = response.json()["candidates"][0]["content"]["parts"]
            reply = "\n".join(p.get("text", "") for p in parts if not p.get("thought")).strip()
            if not reply:
                raise ValueError()
            return {"reply": reply[:16000]}
    except (httpx.HTTPError, ValueError, KeyError, IndexError, TypeError, AttributeError):
        raise HTTPException(502, "Chat provider unavailable") from None
