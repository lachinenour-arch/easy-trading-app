class EgxFeeBreakdown {
  final double orderValue;
  final bool isSameDayT0;
  final bool brokerageWaived;
  final int transactions;
  final double fixedBrokerage;
  final double variableBrokerage;
  final double egxFee;
  final double mcdrFee;
  final double fraFee;
  final double riskInsuranceFee;
  final double stampDutyFinal;
  final double stampDutyUpfrontBuy;

  const EgxFeeBreakdown({
    required this.orderValue,
    required this.isSameDayT0,
    required this.brokerageWaived,
    required this.transactions,
    required this.fixedBrokerage,
    required this.variableBrokerage,
    required this.egxFee,
    required this.mcdrFee,
    required this.fraFee,
    required this.riskInsuranceFee,
    required this.stampDutyFinal,
    required this.stampDutyUpfrontBuy,
  });

  double get brokerageTotal => fixedBrokerage + variableBrokerage;
  double get thirdPartyTotal =>
      egxFee + mcdrFee + fraFee + riskInsuranceFee + stampDutyFinal;
  double get totalFee => brokerageTotal + thirdPartyTotal;
  double get t0RefundEstimate =>
      isSameDayT0 ? (stampDutyUpfrontBuy - stampDutyFinal) : 0.0;
  double get effectiveRatePct => orderValue > 0 ? (totalFee / orderValue) * 100 : 0;

  static double _clamp(double v, double minVal, double maxVal) {
    if (v < minVal) return minVal;
    if (v > maxVal) return maxVal;
    return v;
  }

  /// Calculates EGX stock/ETF order fees per Thndr's 2026 published fee schedule.
  /// - Fixed brokerage: 2.00 EGP/order (waived on eligible Trader plan orders)
  /// - Variable brokerage: 0.1% of executed value/order
  /// - EGX: 0.01% (max 5,000 EGP)
  /// - MCDR: 0.01% (max 5,000 EGP)
  /// - FRA: 0.005% per executed transaction (min 1.00 EGP, max 250.00 EGP)
  /// - Risk Insurance: 0.005% (max 5,000 EGP)
  /// - Stamp Duty (Damgha): 0.025% T0, 0.05% T1/T2
  ///   (Upfront buy charge applies 0.05%; T0 difference refunded post-session.)
  static EgxFeeBreakdown calculate({
    required double orderValue,
    bool isSameDayT0 = false,
    bool brokerageWaived = false,
    int transactions = 1,
  }) {
    final safeVal = orderValue < 0 ? 0.0 : orderValue;
    final txCount = transactions < 1 ? 1 : transactions;

    final fixedBrok = (brokerageWaived || safeVal == 0) ? 0.0 : 2.0;
    final varBrok = brokerageWaived ? 0.0 : safeVal * 0.001;

    final egx = _clamp(safeVal * 0.0001, 0.0, 5000.0);
    final mcdr = _clamp(safeVal * 0.0001, 0.0, 5000.0);
    final txVal = safeVal / txCount;
    final fraPerTx = safeVal == 0 ? 0.0 : _clamp(txVal * 0.00005, 1.0, 250.0);
    final fra = fraPerTx * txCount;
    final riskIns = _clamp(safeVal * 0.00005, 0.0, 5000.0);

    final stampUpfront = safeVal * 0.0005;
    final stampFinal = isSameDayT0 ? safeVal * 0.00025 : stampUpfront;

    return EgxFeeBreakdown(
      orderValue: safeVal,
      isSameDayT0: isSameDayT0,
      brokerageWaived: brokerageWaived,
      transactions: txCount,
      fixedBrokerage: fixedBrok,
      variableBrokerage: varBrok,
      egxFee: egx,
      mcdrFee: mcdr,
      fraFee: fra,
      riskInsuranceFee: riskIns,
      stampDutyFinal: stampFinal,
      stampDutyUpfrontBuy: stampUpfront,
    );
  }
}

class RiskPlan {
  final int shares;
  final double orderValue;
  final double maxRiskBudget;
  final EgxFeeBreakdown buyFees;
  final EgxFeeBreakdown sellFees;
  final double netRiskEgp;
  final double netRewardEgp;
  final double netRR;
  final double breakevenPrice;

  const RiskPlan({
    required this.shares,
    required this.orderValue,
    required this.maxRiskBudget,
    required this.buyFees,
    required this.sellFees,
    required this.netRiskEgp,
    required this.netRewardEgp,
    required this.netRR,
    required this.breakevenPrice,
  });

  static RiskPlan compute({
    required double accountEquity,
    required double riskPct,
    required double entry,
    required double stopLoss,
    required double target,
    required bool isSameDayT0,
    required bool brokerageWaived,
    required int transactions,
  }) {
    final maxRisk = accountEquity * (riskPct / 100.0);
    final stopDist = (entry - stopLoss).abs();
    int shares = 0;
    if (stopDist > 0 && entry > 0) {
      final byRisk = (maxRisk / stopDist).floor();
      final byCash = (accountEquity / entry).floor();
      shares = byRisk < byCash ? byRisk : byCash;
      if (shares < 0) shares = 0;
    }

    final val = shares * entry;
    final exitVal = shares * target;
    final stopVal = shares * stopLoss;
    final buyFees = EgxFeeBreakdown.calculate(
      orderValue: val,
      isSameDayT0: isSameDayT0,
      brokerageWaived: brokerageWaived,
      transactions: transactions,
    );
    final sellFeesTarget = EgxFeeBreakdown.calculate(
      orderValue: exitVal,
      isSameDayT0: isSameDayT0,
      brokerageWaived: brokerageWaived,
      transactions: transactions,
    );
    final sellFeesStop = EgxFeeBreakdown.calculate(
      orderValue: stopVal,
      isSameDayT0: isSameDayT0,
      brokerageWaived: brokerageWaived,
      transactions: transactions,
    );

    final grossReward = (target - entry) * shares;
    final grossRisk = (entry - stopLoss) * shares;
    final netReward = grossReward - buyFees.totalFee - sellFeesTarget.totalFee;
    final netRisk = grossRisk + buyFees.totalFee + sellFeesStop.totalFee;
    final netRR = netRisk > 0 ? netReward / netRisk : 0.0;
    final breakeven = shares > 0
        ? (val + buyFees.totalFee + sellFeesTarget.totalFee) / shares
        : entry;

    return RiskPlan(
      shares: shares,
      orderValue: val,
      maxRiskBudget: maxRisk,
      buyFees: buyFees,
      sellFees: sellFeesTarget,
      netRiskEgp: netRisk,
      netRewardEgp: netReward,
      netRR: netRR,
      breakevenPrice: breakeven,
    );
  }
}
