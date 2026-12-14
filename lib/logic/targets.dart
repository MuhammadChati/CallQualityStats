import 'analytics.dart';

/// Sales KPIs and their targets.
class Kpi {
  const Kpi(this.label, this.value, {this.target, this.percent = true, this.hint = ''});
  final String label;
  final double? Function(Metrics) value;

  /// Target as a ratio (0.08 = 8%, 1.18 = 118%). Null = no set target.
  final double? target;
  final bool percent;
  final String hint;

  String format(double v) => percent ? '${(v * 100).toStringAsFixed(1)}%' : v.toStringAsFixed(2);
}

final salesKpis = [
  Kpi('Mobile sales', (m) => m.mobileRate, target: .08, hint: 'per call'),
  Kpi('TV sales', (m) => m.tvRate, target: .04, hint: 'per call'),
  Kpi('Enrich', (m) => m.enrich, target: 1.18, hint: 'new vs previous value'),
  Kpi('Recontracting', (m) => m.recontractRate, target: .30, hint: 'of eligible calls'),
  Kpi('Transactions / call', (m) => m.transactionsPerCall, percent: false, hint: 'average'),
];
