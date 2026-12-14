import 'package:material_ui/material_ui.dart';

/// What a goal is measured against. Most metrics are calculated automatically
/// from logged calls over the last 30 days; [manual] goals are self-scored.
enum GoalMetric {
  mobileRate('Mobile sales per call', '%', Icons.smartphone_rounded),
  tvRate('TV sales per call', '%', Icons.tv_rounded),
  enrich('Enrich (new vs previous value)', '%', Icons.auto_graph_rounded),
  recontractRate('Recontract rate (eligible calls)', '%', Icons.autorenew_rounded),
  transactionsPerCall('Transactions per call', '', Icons.receipt_long_rounded),
  conversionRate('Sales conversion', '%', Icons.percent_rounded),
  opportunityConversion('Opportunity conversion', '%', Icons.track_changes_rounded),
  offerRate('Offer rate on opportunities', '%', Icons.campaign_outlined),
  avgConfidence('Average confidence', '/5', Icons.bolt_rounded),
  objectionAttempts('Objections attempted', '%', Icons.shield_outlined),
  needsDiscovery('Needs identified', '%', Icons.search_rounded),
  valueExplained('Value explained', '%', Icons.diamond_outlined),
  reflectionsPerDay('Reflections per working day', '', Icons.edit_note_rounded),
  upsellAcceptance('Upsell acceptance', '%', Icons.trending_up_rounded),
  manual('Self-assessed progress', '%', Icons.flag_outlined);

  const GoalMetric(this.label, this.unit, this.icon);
  final String label;
  final String unit;
  final IconData icon;

  static GoalMetric parse(String? s) =>
      values.firstWhere((v) => v.name == s, orElse: () => manual);
}

enum GoalStatus { active, completed, archived }

@immutable
class Goal {
  const Goal({
    required this.id,
    required this.title,
    required this.metric,
    required this.baseline,
    required this.target,
    required this.createdAt,
    this.description = '',
    this.manualProgress = 0,
    this.status = GoalStatus.active,
    this.completedAt,
  });

  final String id;
  final String title;
  final String description;
  final GoalMetric metric;
  final double baseline;
  final double target;

  /// Only used by [GoalMetric.manual], 0–100.
  final double manualProgress;
  final GoalStatus status;
  final DateTime createdAt;
  final DateTime? completedAt;

  Goal copyWith({
    String? title,
    String? description,
    GoalMetric? metric,
    double? baseline,
    double? target,
    double? manualProgress,
    GoalStatus? status,
    DateTime? Function()? completedAt,
  }) =>
      Goal(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        metric: metric ?? this.metric,
        baseline: baseline ?? this.baseline,
        target: target ?? this.target,
        manualProgress: manualProgress ?? this.manualProgress,
        status: status ?? this.status,
        createdAt: createdAt,
        completedAt: completedAt != null ? completedAt() : this.completedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'metric': metric.name,
        'baseline': baseline,
        'target': target,
        'manualProgress': manualProgress,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
      };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Goal',
        description: j['description'] as String? ?? '',
        metric: GoalMetric.parse(j['metric'] as String?),
        baseline: (j['baseline'] as num?)?.toDouble() ?? 0,
        target: (j['target'] as num?)?.toDouble() ?? 0,
        manualProgress: (j['manualProgress'] as num?)?.toDouble() ?? 0,
        status: GoalStatus.values.firstWhere((s) => s.name == j['status'],
            orElse: () => GoalStatus.active),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ??
            DateTime.now(),
        completedAt: DateTime.tryParse(j['completedAt'] as String? ?? ''),
      );
}
