class AppSettings {
  final String proxyUrl;
  final String cppEngineUrl;
  final String apiToken;
  final double accountEquity;
  final double defaultRiskPct;
  final bool traderPlanWaived;

  const AppSettings({
    this.proxyUrl = 'http://192.168.1.100:8000',
    this.cppEngineUrl = 'http://192.168.1.100:8080',
    this.apiToken = '',
    this.accountEquity = 50000.0,
    this.defaultRiskPct = 1.5,
    this.traderPlanWaived = false,
  });

  AppSettings copyWith({
    String? proxyUrl,
    String? cppEngineUrl,
    String? apiToken,
    double? accountEquity,
    double? defaultRiskPct,
    bool? traderPlanWaived,
  }) {
    return AppSettings(
      proxyUrl: proxyUrl ?? this.proxyUrl,
      cppEngineUrl: cppEngineUrl ?? this.cppEngineUrl,
      apiToken: apiToken ?? this.apiToken,
      accountEquity: accountEquity ?? this.accountEquity,
      defaultRiskPct: defaultRiskPct ?? this.defaultRiskPct,
      traderPlanWaived: traderPlanWaived ?? this.traderPlanWaived,
    );
  }
}

class Position {
  final String id;
  final String symbol;
  final String name;
  final int shares;
  final double entryPrice;
  final double currentPrice;
  final double stopLoss;
  final double takeProfit;
  final String settlement; // T0 or T1/T2

  const Position({
    required this.id,
    required this.symbol,
    required this.name,
    required this.shares,
    required this.entryPrice,
    required this.currentPrice,
    required this.stopLoss,
    required this.takeProfit,
    this.settlement = 'T1/T2',
  });

  double get marketValue => shares * currentPrice;
  double get costBasis => shares * entryPrice;
  double get unrealizedPnl => marketValue - costBasis;
  double get unrealizedPct => costBasis > 0 ? (unrealizedPnl / costBasis) * 100 : 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'name': name,
        'shares': shares,
        'entryPrice': entryPrice,
        'currentPrice': currentPrice,
        'stopLoss': stopLoss,
        'takeProfit': takeProfit,
        'settlement': settlement,
      };

  factory Position.fromJson(Map<String, dynamic> json) => Position(
        id: (json['id'] ?? '').toString(),
        symbol: (json['symbol'] ?? '').toString(),
        name: (json['name'] ?? json['symbol'] ?? '').toString(),
        shares: (json['shares'] as num?)?.toInt() ?? 0,
        entryPrice: (json['entryPrice'] as num?)?.toDouble() ?? 0.0,
        currentPrice: (json['currentPrice'] as num?)?.toDouble() ?? 0.0,
        stopLoss: (json['stopLoss'] as num?)?.toDouble() ?? 0.0,
        takeProfit: (json['takeProfit'] as num?)?.toDouble() ?? 0.0,
        settlement: (json['settlement'] ?? 'T1/T2').toString(),
      );
}

class ScannerSetup {
  final String symbol;
  final String name;
  final String setupType; // ORB, VWAP, FLAG, BOUNCE
  final String bias; // LONG, SHORT
  final double price;
  final double entry;
  final double stopLoss;
  final double target;
  final double confidence;
  final String note;

  const ScannerSetup({
    required this.symbol,
    required this.name,
    required this.setupType,
    required this.bias,
    required this.price,
    required this.entry,
    required this.stopLoss,
    required this.target,
    required this.confidence,
    required this.note,
  });

  double get riskPerShare => (entry - stopLoss).abs();
  double get rewardPerShare => (target - entry).abs();
  double get rr => riskPerShare > 0 ? rewardPerShare / riskPerShare : 0;

  factory ScannerSetup.fromJson(Map<String, dynamic> json) => ScannerSetup(
        symbol: (json['symbol'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        setupType: (json['setupType'] ?? 'ORB').toString(),
        bias: (json['bias'] ?? 'LONG').toString(),
        price: (json['price'] as num?)?.toDouble() ?? 0.0,
        entry: (json['entry'] as num?)?.toDouble() ?? 0.0,
        stopLoss: (json['stopLoss'] as num?)?.toDouble() ?? 0.0,
        target: (json['target'] as num?)?.toDouble() ?? 0.0,
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
        note: (json['note'] ?? '').toString(),
      );
}
