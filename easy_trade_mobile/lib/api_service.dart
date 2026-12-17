import 'package:flutter/foundation.dart' show kIsWeb;
import 'guard.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class EasyTradeApi {
  static final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  static const _kProxy = 'et_proxy_url';
  static const _kCpp = 'et_cpp_url';
  static const _kToken = 'et_api_token';
  static const _kEquity = 'et_equity';
  static const _kRiskPct = 'et_risk_pct';
  static const _kWaived = 'et_waived';
  static const _kPositions = 'et_positions_json';

  static Future<AppSettings> loadSettings() async {
    final proxy = await _prefs.getString(_kProxy);
    final cpp = await _prefs.getString(_kCpp);
    final token = kIsWeb ? null : await _prefs.getString(_kToken);
    final equity = await _prefs.getDouble(_kEquity);
    final riskPct = await _prefs.getDouble(_kRiskPct);
    final waived = await _prefs.getBool(_kWaived);
    return AppSettings(
      proxyUrl: proxy ?? 'http://192.168.1.100:8000',
      cppEngineUrl: cpp ?? 'http://192.168.1.100:8080',
      apiToken: token ?? '',
      accountEquity: equity ?? 50000.0,
      defaultRiskPct: riskPct ?? 1.5,
      traderPlanWaived: waived ?? false,
    );
  }

  static Future<void> saveSettings(AppSettings s) async {
    await _prefs.setString(_kProxy, s.proxyUrl.trim());
    await _prefs.setString(_kCpp, s.cppEngineUrl.trim());
    if (!kIsWeb) await _prefs.setString(_kToken, s.apiToken.trim());
    await _prefs.setDouble(_kEquity, s.accountEquity);
    await _prefs.setDouble(_kRiskPct, s.defaultRiskPct);
    await _prefs.setBool(_kWaived, s.traderPlanWaived);
  }

  static List<Position> sandboxPositions() => const [
        Position(
          id: 'demo-comi',
          symbol: 'COMI',
          name: 'Commercial Intl Bank',
          shares: 120,
          entryPrice: 92.40,
          currentPrice: 95.80,
          stopLoss: 89.50,
          takeProfit: 101.00,
          settlement: 'T1/T2',
        ),
        Position(
          id: 'demo-tmgh',
          symbol: 'TMGH',
          name: 'Talaat Moustafa Group',
          shares: 250,
          entryPrice: 54.10,
          currentPrice: 56.30,
          stopLoss: 51.80,
          takeProfit: 61.00,
          settlement: 'T1/T2',
        ),
        Position(
          id: 'demo-swdy',
          symbol: 'SWDY',
          name: 'Elsewedy Electric',
          shares: 100,
          entryPrice: 83.20,
          currentPrice: 81.90,
          stopLoss: 79.40,
          takeProfit: 90.50,
          settlement: 'T0',
        ),
      ];

  static List<ScannerSetup> sandboxSetups() => const [
        ScannerSetup(
          symbol: 'COMI',
          name: 'Commercial Intl Bank',
          setupType: 'ORB',
          bias: 'LONG',
          price: 95.80,
          entry: 96.00,
          stopLoss: 93.40,
          target: 102.50,
          confidence: 86,
          note: 'Opening-range breakout above prior session high with steady volume.',
        ),
        ScannerSetup(
          symbol: 'ABUK',
          name: 'Abu Qir Fertilizers',
          setupType: 'VWAP',
          bias: 'LONG',
          price: 59.40,
          entry: 59.50,
          stopLoss: 57.60,
          target: 64.20,
          confidence: 81,
          note: 'Clean VWAP reclaim on pullback; tight risk box below session low.',
        ),
        ScannerSetup(
          symbol: 'HRHO',
          name: 'EFG Holding',
          setupType: 'FLAG',
          bias: 'LONG',
          price: 24.85,
          entry: 25.00,
          stopLoss: 23.90,
          target: 27.60,
          confidence: 78,
          note: 'Bull flag consolidation holding 50% impulse retracement.',
        ),
        ScannerSetup(
          symbol: 'EAST',
          name: 'Eastern Company',
          setupType: 'BOUNCE',
          bias: 'LONG',
          price: 31.10,
          entry: 31.25,
          stopLoss: 29.85,
          target: 34.40,
          confidence: 73,
          note: 'Liquidity sweep under intraday support followed by reclaim candle.',
        ),
      ];

  static Future<List<Position>> loadLocalPositions() async {
    final raw = await _prefs.getString(_kPositions);
    if (raw == null || raw.isEmpty) return sandboxPositions();
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Position.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return sandboxPositions();
    }
  }

  static Future<void> saveLocalPositions(List<Position> list) async {
    await _prefs.setString(
      _kPositions,
      jsonEncode(list.map((p) => p.toJson()).toList()),
    );
  }

  static Map<String, String> _headers(AppSettings s) => {
        'Content-Type': 'application/json',
        if (s.apiToken.isNotEmpty) 'Authorization': 'Bearer ${s.apiToken}',
      };

  static Future<Map<String, dynamic>> checkHealth(AppSettings s) async {
    final uri = Uri.parse('${s.proxyUrl.replaceAll(RegExp(r"/+$"), "")}/health');
    final resp = await http.get(uri, headers: _headers(s)).timeout(
          const Duration(seconds: 4),
        );
    if (resp.statusCode == 200) {
      return jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    }
    throw Exception('HTTP ${resp.statusCode}');
  }

  static Future<List<Position>> fetchPositions(AppSettings s) async {
    final uri =
        Uri.parse('${s.proxyUrl.replaceAll(RegExp(r"/+$"), "")}/api/positions');
    final resp = await http.get(uri, headers: _headers(s)).timeout(
          const Duration(seconds: 5),
        );
    if (resp.statusCode == 200) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      final items = engineRows(data, 'positions');
      return items
          .map((e) => Position.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Positions HTTP ${resp.statusCode}');
  }

  static Future<List<ScannerSetup>> fetchScans(AppSettings s) async {
    final uri =
        Uri.parse('${s.proxyUrl.replaceAll(RegExp(r"/+$"), "")}/api/scan');
    final resp = await http.get(uri, headers: _headers(s)).timeout(
          const Duration(seconds: 5),
        );
    if (resp.statusCode == 200) {
      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      final items = engineRows(data, 'setups');
      return items
          .map((e) => ScannerSetup.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Scan HTTP ${resp.statusCode}');
  }

  static Future<Map<String, dynamic>> analyzeChartImage({
    required AppSettings settings,
    required List<int> imageBytes,
    required String timeframe,
    required String notes,
  }) async {
    final base = settings.proxyUrl.replaceAll(RegExp(r"/+$"), "");
    final uri = Uri.parse('$base/api/vision/analyze');
    final req = http.MultipartRequest('POST', uri);
    if (settings.apiToken.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer ${settings.apiToken}';
    }
    req.fields['timeframe'] = timeframe;
    req.fields['notes'] = notes;
    req.files.add(http.MultipartFile.fromBytes('image', imageBytes, filename: 'chart'));

    final streamed = await req.send().timeout(const Duration(seconds: 30));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode == 200) {
      return jsonDecode(body) as Map<String, dynamic>;
    }
    throw Exception('Vision HTTP ${streamed.statusCode}: $body');
  }
}
