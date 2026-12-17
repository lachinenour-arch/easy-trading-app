bool engineReady(Map health) => health['status']=='ok' && health['cpp_engine_online']==true;

List engineRows(dynamic data, String key) {
  if (data is! Map || data['source'] != 'engine' || data[key] is! List) {
    throw const FormatException('Engine data unavailable');
  }
  return data[key] as List;
}

bool positive(String input) {
  final v = double.tryParse(input);
  return v != null && v.isFinite && v > 0 && v <= 1e15;
}
bool fills(String input) => (int.tryParse(input) ?? 0) > 0;
bool validBudget(String equity,String pct) =>
    positive(equity) && positive(pct) && double.parse(pct)<=100;
bool validPlan(String equity,String pct,String entry,String stop,String target,String count) =>
    validBudget(equity,pct) && fills(count) && [entry,stop,target].every(positive) &&
    double.parse(stop)<double.parse(entry) && double.parse(entry)<double.parse(target) &&
    (double.parse(equity)/(double.parse(entry)-double.parse(stop))).isFinite;
