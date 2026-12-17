import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class EasyTradeApi {
  static final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  static const _kProxy = 'et_proxy_url';
  static const _kToken = 'et_api_token';
  static const _kEquity = 'et_equity';
  static const _kRiskPct = 'et_risk_pct';
  static const _kWaived = 'et_waived';


  // Keep user-entered lots separate from legacy examples and never persist a quote.
  static const _lots = 'et_portfolio_v2';
  static Future<List<Position>> loadLots() async {
    final raw = await _prefs.getString(_lots);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((v) => Position.fromJson(v as Map<String,dynamic>)).toList();
  }

  static Future<void> saveLots(List<Position> lots) =>
    _prefs.setString(_lots, jsonEncode(lots.map((p) => p.toJson()..remove('currentPrice')).toList()));

  static Future<AppSettings> loadSettings() async {
    final proxy = await _prefs.getString(_kProxy);
    final token = kIsWeb ? null : await _prefs.getString(_kToken);
    final equity = await _prefs.getDouble(_kEquity);
    final riskPct = await _prefs.getDouble(_kRiskPct);
    final waived = await _prefs.getBool(_kWaived);
    return AppSettings(
      proxyUrl: kIsWeb && Uri.base.origin == 'http://127.0.0.1:8740' ? Uri.base.origin : (proxy ?? (kIsWeb ? Uri.base.origin : '')),
      apiToken: token ?? '',
      accountEquity: equity ?? 50000.0,
      defaultRiskPct: riskPct ?? 1.5,
      traderPlanWaived: waived ?? false,
    );
  }

  static Future<void> saveSettings(AppSettings s) async {
    await _prefs.setString(_kProxy, s.proxyUrl.trim());
    if (!kIsWeb) await _prefs.setString(_kToken, s.apiToken.trim());
    await _prefs.setDouble(_kEquity, s.accountEquity);
    await _prefs.setDouble(_kRiskPct, s.defaultRiskPct);
    await _prefs.setBool(_kWaived, s.traderPlanWaived);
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

  static Future<Map<String,dynamic>> scan(AppSettings s) async {
    final uri=Uri.parse(s.proxyUrl.replaceFirst(RegExp(r'/+$'),'')+'/api/scan');
    final response=await http.get(uri,headers:_headers(s))
        .timeout(const Duration(seconds:12));
    if(response.statusCode!=200) throw const FormatException('Invalid feed');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String,dynamic>;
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
