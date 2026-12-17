# Easy Trade — Mobile App, Backend Proxy & CI Builder

Complete rebranded **Easy Trade** application package designed to pair with your local C++17 trading engine (`:8080`), Python AI vision proxy (`:8000`), and the standalone `easy_trade_dashboard.html` dashboard.

## What's Inside
- `easy_trade_mobile/` — Material 3 dark-mode Flutter app named **Easy Trade** (`com.easytrade.easy_trade`):
  - **Desk Tab:** Portfolio exposure, unrealized P&L, add/remove positions, pull-to-refresh sync (`Sandbox` fallback when offline).
  - **Scanner Tab:** Filterable setup radar (`ORB`, `VWAP`, `FLAG`, `BOUNCE`) with one-tap handoff to Risk & Fee Desk.
  - **Risk & Fee Tab:** Verified 2026 Thndr/EGX fee calculator (`5,000 EGP` single-fill T1/T2 buy test = `11.75 EGP`) + position sizer & net R:R desk.
  - **Vision Tab:** Pick/capture chart screenshots via `image_picker` and post to `POST /api/vision/analyze`.
  - **Settings Tab:** Configure LAN proxy URL (`:8000`), C++17 engine URL (`:8080`), optional Bearer token, equity, and default risk %. Saved via `SharedPreferencesAsync`.
  - `assets/icon/icon.png` — Custom 1024×1024 Easy Trade launcher icon.
- `backend/` — FastAPI proxy (`server.py`) with `/health`, `/api/positions`, `/api/scan`, `/api/fees/egx`, and `/api/vision/analyze`.
- `.github/workflows/build_easy_trade.yml` — GitHub Actions pipeline to build the Android `.apk` in the cloud (no local Android Studio required) and an unsigned iOS check on macOS.

## 1. Run the Python Backend Proxy (PC)
```bash
cd backend
pip install -r requirements.txt
# Optional for live chart analysis:
# export GEMINI_API_KEY="your_key"   (Windows PowerShell: $env:GEMINI_API_KEY="your_key")
uvicorn server:app --host 0.0.0.0 --port 8000
```
Allow inbound ports `8000` and `8080` on Windows Firewall, and keep your phone and PC on the same Wi-Fi network. Use your PC's IPv4 address (from `ipconfig` / `ifconfig`) inside Easy Trade **Settings** (never `localhost`).

## 2. Build the Flutter Mobile App Locally
If Flutter is installed on your machine:
```bash
cd easy_trade_mobile
flutter create . --project-name easy_trade --org com.easytrade --platforms=android,ios,web
# Copy/verify AndroidManifest.xml labels, cleartext HTTP, and ACTION_SEND filter
# Merge ios/Runner/Info.plist.easy_trade_snippet keys into ios/Runner/Info.plist
flutter pub get
dart run flutter_launcher_icons
flutter build apk --release
```
The compiled Android installer appears at:
`build/app/outputs/flutter-apk/app-release.apk`

### Installing on iPhone (iOS)
- **With a Mac + free Apple ID:** Run `flutter run` with your iPhone plugged in via USB, enable **Settings > Privacy & Security > Developer Mode**, and trust your Apple ID profile under **Settings > General > VPN & Device Management**. Free personal profiles expire every **7 days**.
- **Without a Mac:** Use the GitHub Actions workflow (`build-ios-unsigned`) to validate compilation, or serve `easy_trade_dashboard.html` over your Wi-Fi network and add it to your iPhone Home Screen via **Safari > Share > Add to Home Screen** (no 7-day expiry).

### Optional: Native Share-from-Thndr Sheet
The `AndroidManifest.xml` already includes the `ACTION_SEND` `image/*` intent filter. To automatically catch shared images when launching the app, uncomment `receive_sharing_intent` in `pubspec.yaml`, and on iOS enable Swift Package Manager (`flutter config --enable-swift-package-manager`), add a Share Extension target subclassing `RSIShareViewController`, configure a shared App Group, and add `SceneDelegate`.

## 3. Cloud APK Build (No Local SDK Needed)
1. Push this entire folder to a GitHub repository.
2. Open the **Actions** tab and run **Build Easy Trade Mobile App**.
3. Download `app-release.apk` directly from the run artifacts (uploaded unzipped via `archive: false`) and install it on Android.
