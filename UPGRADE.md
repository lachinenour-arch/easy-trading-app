# Easy Trade 1.1

Run the updated proxy from backend with Python 3.11+ and requirements.txt installed. Set GEMINI_API_KEY and GEMINI_MODEL on the server for AI, and EASY_TRADE_TOKEN for access control. Start uvicorn server:app --host 0.0.0.0 --port 8000 on a trusted private network. Use an HTTPS proxy for real data. The app stores its optional token in local preferences. Never enter brokerage credentials. Set CPP_ENGINE_URL on the server to select the engine.

Enter the proxy URL and matching token in Settings. Engine snapshots require health and both feeds. Test by stopping the engine, refreshing and checking for Practice workspace. Empty successful lists must clear old rows. The app does not execute orders. Calculations are estimates using the existing fee formulas.

AI Chat works without a chart. For chart context, select an image under Chart review, analyze it, then ask a question above. Gemini receives the submitted image and notes for analysis, and chat text with the latest summary for follow-ups. No broker login or direct feed is included.

Push branch upgrade/easy-trade-assistant or run Build Easy Trade Mobile App manually. Download the easy-trade-android artifact and extract app-release.apk. This is a test build using Flutter template signing. For local Windows builds run Build-Android.ps1 from the project root with Flutter stable, JDK and Android SDK installed.
