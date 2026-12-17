"""Easy Trade Backend Proxy & Vision Bridge.

Run on your PC so your phone can reach it over Wi-Fi:
    uvicorn server:app --host 0.0.0.0 --port 8000

Environment variables:
    GEMINI_API_KEY  (optional: enables live chart screenshot analysis)
    GEMINI_MODEL    (default: gemini-3.1-flash-lite)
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
from assistant_logic import chat_payload
from engine import scan
from datetime import datetime, timezone, timedelta
import csv
from zoneinfo import ZoneInfo

GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3.1-flash-lite").strip()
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


@app.get("/health")
async def health(authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    return {"status":"ok","engine":"python","vision_configured":bool(GEMINI_API_KEY),
            "feed_configured":bool(os.getenv("EGX_FEED_URL"))}


@app.post("/api/fees/egx")
async def fees_egx(req: FeeRequest, authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    return compute_egx_fees(req)


@app.get("/api/scan")
async def scan_market(authorization: str | None = Header(default=None)):
    _check_auth(authorization)
    url=os.getenv("EGX_FEED_URL","")
    if not url.startswith("https://"):
        raise HTTPException(503, "Online feed not configured")
    headers={"Cache-Control":"no-cache"}
    token=os.getenv("EGX_FEED_TOKEN")
    if token:
        headers["Authorization"]="Bearer "+token
    try:
        async with httpx.AsyncClient(timeout=8) as client:
            response=await client.get(url,headers=headers)
            response.raise_for_status()
        payload=response.json()
        if payload["exchange"]!="EGX" or payload["currency"]!="EGP" or payload["realtime"] is not True:
            raise ValueError()
        stamp=datetime.fromisoformat(payload["asOf"])
        age=datetime.now(timezone.utc)-stamp
        if not timedelta(seconds=-5)<=age<=timedelta(seconds=60):
            raise ValueError()
        result=scan(payload["bars"])
        if any(v["date"]!=stamp.astimezone(ZoneInfo("Africa/Cairo")).date().isoformat() for v in result["prices"].values()):
            raise ValueError()
        result["asOf"]=stamp.isoformat()
        return result
    except (ValueError, TypeError, KeyError, AttributeError, httpx.HTTPError, csv.Error):
        raise HTTPException(502, "Online prices unavailable or out of date") from None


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
