# Easy Trade 1.4.1

Flutter web and Android with a Python scanner and optional Gemini assistant. No brokerage integration or order submission. Markets opens the EGX.news site directly over HTTPS. Charts uses separate, delayed TradingView widgets. Portfolio lots are saved in device preferences without market quotes. Tap a ticker to open its online chart. There are no sample quotes.

## Desktop web
Extract the web build separately. From the source root with Python 3.11+ run
```
python -m pip install -r backend/requirements.txt
python backend/run_local.py /path/to/extracted/web
```
Open http://127.0.0.1:8740/ on this computer. Set GEMINI_API_KEY in the server environment before starting for chat and image analysis. Never include it in a build. This launcher is loopback only.

## Scanner
Without an API feed, Scanner opens the delayed TradingView Egypt screener. Portfolio shows purchase costs. Custom signals and automatic valuation require a separate authorized online data adapter. Set EGX_FEED_URL to the HTTPS endpoint and optionally EGX_FEED_TOKEN for bearer authentication. The adapter should return JSON with exchange EGX, currency EGP, realtime true, asOf (ISO timestamp with timezone of the exchange snapshot), and bars (a CSV string including symbol,date,open,high,low,close,volume and six daily bars per symbol including the current session). Do not retimestamp stale prices. No adapter or subscription is bundled. Quotes older than one minute, wrong currencies, noncurrent bars and delayed feeds are rejected. Refresh runs every 30 seconds while viewing Scanner or Portfolio. Prices are never filled from storage. Automatic portfolio value and unrealized gain require every holding to have a quote. Market content is hosted by the provider and cannot populate the scanner directly.

## Mobile
For scanner and AI deploy backend/server.py behind HTTPS with a strong EASY_TRADE_TOKEN and optional GEMINI_API_KEY. From backend run uvicorn server:app --host 127.0.0.1 --port 8000 behind the HTTPS gateway. Set the HTTPS URL and access token in Settings. Mobile stores that access token in app preferences. EGX widgets work independently of the server.

Run python -m unittest discover -s backend and flutter test test/guard_test.dart (from easy_trade_mobile for Flutter).
