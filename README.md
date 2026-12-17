# Easy Trade 1.4.0

Flutter web and Android with a Python scanner and optional Gemini assistant. No brokerage integration or order submission. Practice holdings and prices are saved locally and start with examples.

## Desktop web
Extract the web build separately. From the source root with Python 3.11+ run
```
python -m pip install -r backend/requirements.txt
python backend/run_local.py /path/to/extracted/web
```
Open http://127.0.0.1:8740/ on this computer. Set GEMINI_API_KEY in the server environment before starting for chat and image analysis. Never include it in a build. This launcher is loopback only.

## Scanner
Paste CSV including the header symbol,date,open,high,low,close,volume with ISO dates and six or more distinct trading days per symbol. Or set EGX_CSV to a local CSV file updated by your data provider. Refresh rereads it. The scanner compares each last bar to five preceding bars for breakouts, bounces and reclaims. It displays hypothetical plans. It cannot extract data from the independent TradingView widgets. These require internet and can be delayed or unavailable.

## Mobile
For scanner and AI deploy backend/server.py behind HTTPS with a strong EASY_TRADE_TOKEN and optional GEMINI_API_KEY. From backend run uvicorn server:app --host 127.0.0.1 --port 8000 behind the HTTPS gateway. Set the HTTPS URL and access token in Settings. Mobile stores that access token in app preferences. EGX widgets work independently of the server.

Run python -m unittest discover -s backend and flutter test test/guard_test.dart (from easy_trade_mobile for Flutter).
