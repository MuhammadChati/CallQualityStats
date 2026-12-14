import 'dart:js_interop';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../data/store.dart';
import '../logic/analytics.dart';
import '../logic/coaching.dart';
import '../logic/targets.dart';
import '../models/call_record.dart';
import '../models/goal.dart';
import '../theme/app_theme.dart';
import 'charts.dart';
import 'cloud_panel.dart';
import 'log_call.dart';
import 'widgets.dart';

String fmtPct(double v) => '${(v * 100).toStringAsFixed(1)}%';
String ptsLabel(double? d, String suffix) =>
    d == null ? 'No previous data' : '${d >= 0 ? '+' : ''}${(d * 100).toStringAsFixed(1)} pts $suffix';

// ─────────────────────────────── Overview ───────────────────────────────

class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key});
  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  RangeFilter filter = const RangeFilter(RangePreset.all);

  Future<void> _pick(RangePreset p, AppStore store) async {
    if (p == RangePreset.custom) {
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDateRange: DateTimeRange(start: store.anchor.subtract(const Duration(days: 14)), end: store.anchor),
      );
      if (r == null) return;
      setState(() => filter = RangeFilter(p, custom: DateRange(dayOf(r.start), dayOf(r.end).add(const Duration(days: 1)))));
    } else if (p == RangePreset.month) {
      final months = {for (final r in store.records) monthStart(r.timestamp)}.toList()..sort();
      if (months.isEmpty) months.add(monthStart(store.anchor));
      final m = await showModalBottomSheet<DateTime>(
        context: context,
        builder: (c) => ListView(shrinkWrap: true, children: [
          for (final m in months.reversed)
            ListTile(title: Text(DateFormat('MMMM yyyy').format(m)), onTap: () => Navigator.pop(c, m)),
        ]),
      );
      if (m != null) setState(() => filter = RangeFilter(p, month: m));
    } else {
      setState(() => filter = RangeFilter(p));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final range = filter.resolve(store.anchor, store.records);
    final recs = inRange(store.records, range);
    final m = Metrics(recs);
    final p = Metrics(inRange(store.records, filter.previousOf(range)));
    final g = autoGranularity(range);
    final buckets = bucketize(recs, g);
    final labels = [for (final b in buckets) bucketLabel(b.start, g)];
    final insights = buildInsights(store.records, store.anchor);
    final focus = insights.where((i) => i.kind == InsightKind.focus).firstOrNull ?? insights.firstOrNull;
    final rangeText = '${DateFormat('d MMM yyyy').format(range.start)} – '
        '${DateFormat('d MMM yyyy').format(range.end.subtract(const Duration(days: 1)))}';
    final wide = MediaQuery.sizeOf(context).width > 1100;

    final kpis = [
      StatCard(label: 'Calls logged', value: m.calls.toDouble(), format: (v) => v.round().toString(),
          icon: Icons.call_outlined, delta: p.calls == 0 ? null : (m.calls - p.calls).toDouble(),
          deltaLabel: p.calls == 0 ? 'No previous data' : '${m.calls - p.calls >= 0 ? '+' : ''}${m.calls - p.calls} vs previous'),
      StatCard(label: 'Sales conversion', value: m.conversion, format: fmtPct, highlight: true,
          icon: Icons.trending_up_rounded, delta: delta(m.conversion, p.conversion), deltaLabel: ptsLabel(delta(m.conversion, p.conversion), 'vs previous')),
      StatCard(label: 'Sales completed', value: m.sales.toDouble(), format: (v) => v.round().toString(),
          icon: Icons.sell_outlined, deltaLabel: '${m.offers} offers made'),
      StatCard(label: 'Opportunity conversion', value: m.opportunityConversion, format: fmtPct,
          icon: Icons.track_changes_rounded, delta: delta(m.opportunityConversion, p.opportunityConversion), deltaLabel: '${m.opportunities} genuine opportunities'),
      StatCard(label: 'Avg confidence', value: m.avgConfidence, format: (v) => '${v.toStringAsFixed(1)} / 5',
          icon: Icons.bolt_rounded, delta: delta(m.avgConfidence, p.avgConfidence),
          deltaLabel: p.avgConfidence == null ? 'No previous data' : 'From ${p.avgConfidence!.toStringAsFixed(1)} / 5'),
      StatCard(label: 'Communication (self)', value: m.avgCommunication, format: (v) => '${v.toStringAsFixed(1)} / 5',
          icon: Icons.record_voice_over_outlined, delta: delta(m.avgCommunication, p.avgCommunication), deltaLabel: '${fmtPct(m.resolutionRate ?? 0)} issues resolved'),
      StatCard(label: 'Upsell acceptance', value: m.upsellRate, format: fmtPct,
          icon: Icons.add_chart_rounded, deltaLabel: '+£${m.upsellMonthlyValue.toStringAsFixed(0)}/mo extra value'),
      StatCard(label: 'Avg call duration', value: m.avgDuration, format: (v) => '${v.toStringAsFixed(1)} min',
          icon: Icons.timer_outlined, deltaLabel: '${m.workingDays} working days'),
    ];

    final salesChart = Panel(
      title: 'Product sales vs target',
      subtitle: 'Share of calls (mobile, TV) and of eligible calls (recontracting). Dashed = target',
      child: buckets.isEmpty
          ? const EmptyState('No calls in this period')
          : TrendChart(
              labels: labels,
              series: [
                [for (final b in buckets) b.metrics.mobileRate.let((v) => v * 100)],
                [for (final b in buckets) b.metrics.tvRate.let((v) => v * 100)],
                [for (final b in buckets) b.metrics.recontractRate.let((v) => v * 100)],
              ],
              names: const ['Mobile', 'TV', 'Recontracting'],
              colors: const [AppColors.emerald, AppColors.violet, AppColors.sky],
              targetLines: const [(8, AppColors.emerald), (4, AppColors.violet), (30, AppColors.sky)],
              yFormat: (v) => '${v.toStringAsFixed(v < 10 ? 1 : 0)}%',
            ),
    );

    final enrichChart = Panel(
      title: 'Enrich & transactions per call',
      subtitle: 'Enrich vs 118% target (dashed); transactions per call × 100',
      child: buckets.isEmpty
          ? const EmptyState('No calls in this period')
          : TrendChart(
              labels: labels,
              series: [
                [for (final b in buckets) b.metrics.enrich.let((v) => v * 100)],
                [for (final b in buckets) b.metrics.transactionsPerCall.let((v) => v * 100)],
              ],
              names: const ['Enrich %', 'Transactions / call'],
              colors: const [AppColors.amber, AppColors.teal],
              targetLines: const [(118, AppColors.amber)],
              minY: 20,
              yFormat: (v) => v.round().toString(),
              ),
    );

    final conversionChart = Panel(
      title: 'Sales conversion trend',
      subtitle: 'All calls vs genuine opportunities, by ${g.name}',
      child: buckets.isEmpty
          ? const EmptyState('No calls in this period')
          : TrendChart(
              labels: labels,
              series: [
                [for (final b in buckets) b.metrics.conversion.let((v) => v * 100)],
                [for (final b in buckets) b.metrics.opportunityConversion.let((v) => v * 100)],
              ],
              names: const ['All calls', 'Opportunities'],
              colors: const [AppColors.emerald, AppColors.sky],
              yFormat: (v) => '${v.round()}%',
            ),
    );

    final activity = Panel(
      title: 'Call activity & outcomes',
      subtitle: 'Sales vs unsuccessful offers vs service-only calls',
      child: buckets.isEmpty
          ? const EmptyState('No calls in this period')
          : StackedBars(
              labels: labels,
              stacks: [
                for (final b in buckets)
                  [b.metrics.sales.toDouble(), b.metrics.declined.toDouble(), (b.metrics.calls - b.metrics.offers).toDouble()],
              ],
              names: const ['Sale', 'Offer declined', 'No offer'],
              colors: [AppColors.emerald, AppColors.rose.withValues(alpha: .8), context.surfaces.muted.withValues(alpha: .35)],
            ),
    );

    final confidence = Panel(
      title: 'Confidence & skill development',
      subtitle: 'Self-rated confidence (1–5) and skill rates',
      child: buckets.isEmpty
          ? const EmptyState('No calls in this period')
          : TrendChart(
              labels: labels,
              series: [
                [for (final b in buckets) b.metrics.avgConfidence.let((v) => v * 20)],
                [for (final b in buckets) b.metrics.needsRate.let((v) => v * 100)],
                [for (final b in buckets) b.metrics.benefitsRate.let((v) => v * 100)],
                [for (final b in buckets) b.metrics.objectionAttemptRate.let((v) => v * 100)],
              ],
              names: const ['Confidence', 'Needs identified', 'Value explained', 'Objections handled'],
              colors: const [AppColors.emerald, AppColors.violet, AppColors.sky, AppColors.amber],
              maxY: 100,
              yFormat: (v) => '${v.round()}%',
            ),
    );

    final reasons = Panel(
      title: 'Why offers were declined',
      subtitle: '${m.declined} declined offers',
      child: m.declineReasons.isEmpty
          ? const EmptyState('No declined offers recorded')
          : RankBars(
              color: AppColors.rose,
              items: [for (final e in Metrics.ranked(m.declineReasons).take(6)) MapEntry(e.key.label, e.value)]),
    );

    final areas = Panel(
      title: 'Areas for improvement',
      subtitle: 'From your own reflections',
      child: m.improvementAreas.isEmpty
          ? const EmptyState('Tag improvement areas when logging calls')
          : RankBars(items: [for (final e in Metrics.ranked(m.improvementAreas).take(5)) MapEntry(e.key.label, e.value)]),
    );

    final outcome = Panel(
      title: 'Opportunity outcomes',
      child: Donut(
        values: [m.sales.toDouble(), m.declined.toDouble(), (m.opportunities - m.offersOnOpportunities).toDouble()],
        colors: const [AppColors.emerald, AppColors.rose, AppColors.slate],
        names: const ['Sale', 'Declined', 'No offer made'],
        center: m.opportunities.toString(),
      ),
    );

    final coach = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        gradient: LinearGradient(colors: [
          AppColors.emerald.withValues(alpha: .16),
          AppColors.cyan.withValues(alpha: .06),
        ]),
        border: Border.all(color: AppColors.emerald.withValues(alpha: .3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.auto_awesome, size: 16, color: AppColors.emerald),
          SizedBox(width: 8),
          Text('Your coaching insight', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.emerald)),
        ]),
        const SizedBox(height: 10),
        Text(focus?.title ?? 'Log some calls to get started', style: context.text.titleMedium),
        const SizedBox(height: 6),
        Text(focus?.body ?? '', style: context.text.bodyMedium),
        if (focus != null) ...[const SizedBox(height: 10), Pill(focus.evidence.label, color: AppColors.slate)],
      ]),
    );

    Widget row(List<Widget> xs, [List<int>? flex]) => wide
        ? IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < xs.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(flex: flex?[i] ?? 1, child: xs[i]),
              ],
            ]),
          )
        : Column(children: [for (var i = 0; i < xs.length; i++) ...[if (i > 0) const SizedBox(height: 16), xs[i]]]);

    return ListView(padding: pagePadding(context), children: [
      PageHeader('Overview', 'Your personal development at a glance · $rangeText', actions: [
      ]),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final p in RangePreset.values)
          ChoiceChip(
            label: Text(p == RangePreset.month && filter.preset == p && filter.month != null
                ? DateFormat('MMM yyyy').format(filter.month!)
                : p.label),
            selected: filter.preset == p,
            onSelected: (_) => _pick(p, store),
          ),
      ]),
      const SizedBox(height: 20),
      Text('Sales targets', style: context.text.titleMedium),
      const SizedBox(height: 12),
      ResponsiveGrid(minWidth: 200, children: [
        for (final k in salesKpis)
          TargetCard(label: k.label, value: k.value(m), target: k.target, hint: k.hint,
              previous: p.calls == 0 ? null : k.value(p), format: k.format),
      ]),
      const SizedBox(height: 16),
      row([salesChart, enrichChart], [3, 2]),
      const SizedBox(height: 24),
      Text('Calls & development', style: context.text.titleMedium),
      const SizedBox(height: 12),
      ResponsiveGrid(minWidth: 230, children: kpis),
      const SizedBox(height: 16),
      row([conversionChart, coach], [2, 1]),
      const SizedBox(height: 16),
      row([activity, outcome], [2, 1]),
      const SizedBox(height: 16),
      row([confidence, reasons], [2, 1]),
      const SizedBox(height: 16),
      areas,
    ]);
  }
}

extension _Let on double? {
  double? let(double Function(double) f) => this == null ? null : f(this!);
}

EdgeInsets pagePadding(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  final h = w > 900 ? 32.0 : 16.0;
  return EdgeInsets.fromLTRB(h, 28, h, 48);
}

// ─────────────────────────────── Log a call ───────────────────────────────

class LogCallPage extends StatelessWidget {
  const LogCallPage({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Container(
              decoration: BoxDecoration(
                color: context.surfaces.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.surfaces.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: const LogCallForm(),
            ),
          ),
        ),
      );
}

// ─────────────────────────────── History ───────────────────────────────

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String query = '';
  CallCategory? category;
  String outcome = 'All';

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final q = query.toLowerCase();
    final list = store.records.reversed.where((r) {
      if (category != null && r.category != category) return false;
      if (outcome == 'Sale' && !r.saleCompleted) return false;
      if (outcome == 'Declined' && !r.declinedOffer) return false;
      if (outcome == 'Opportunity' && !r.opportunity) return false;
      if (q.isEmpty) return true;
      return '${r.category.label} ${r.wentWell} ${r.improveNext} ${r.improvementAreas.map((a) => a.label).join(' ')} ${r.declineReason?.label ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return Padding(
      padding: pagePadding(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PageHeader('Call history', '${store.records.length} calls logged', actions: [
          OutlinedButton.icon(
            onPressed: () => _download('callprogress.csv', store.exportCsv(), 'text/csv'),
            icon: const Icon(Icons.table_chart_outlined, size: 16),
            label: const Text('CSV'),
          ),
          OutlinedButton.icon(
            onPressed: () => _download('callprogress-backup.json', store.exportJson(), 'application/json'),
            icon: const Icon(Icons.download_rounded, size: 16),
            label: const Text('JSON backup'),
          ),
          OutlinedButton.icon(
            onPressed: () => _importJson(context, store),
            icon: const Icon(Icons.upload_rounded, size: 16),
            label: const Text('Import'),
          ),
        ]),
        Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 280,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Search notes, tags, reasons…'),
              onChanged: (v) => setState(() => query = v),
            ),
          ),
          DropdownButton<CallCategory?>(
            value: category,
            hint: const Text('All types'),
            underline: const SizedBox(),
            borderRadius: BorderRadius.circular(10),
            items: [
              const DropdownMenuItem(value: null, child: Text('All types')),
              for (final c in CallCategory.values) DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (v) => setState(() => category = v),
          ),
          for (final o in ['All', 'Opportunity', 'Sale', 'Declined'])
            ChoiceChip(label: Text(o), selected: outcome == o, onSelected: (_) => setState(() => outcome = o)),
        ]),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: context.surfaces.card,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(color: context.surfaces.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: list.isEmpty
                ? const EmptyState('No calls match', icon: Icons.history)
                : ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (_, i) => _CallTile(list[i]),
                  ),
          ),
        ),
      ]),
    );
  }

  Future<void> _importJson(BuildContext context, AppStore store) async {
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = '.json,application/json';
    input.onchange = ((web.Event _) async {
      final file = input.files?.item(0);
      if (file == null) return;
      final text = (await file.text().toDart).toDart;
      try {
        final n = store.importJson(text);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported $n calls')));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That file isn\'t a valid CallProgress backup')));
        }
      }
    }).toJS;
    input.click();
  }
}

void _download(String name, String content, String mime) {
  final blob = web.Blob([content.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..click();
  web.URL.revokeObjectURL(url);
}

class _CallTile extends StatelessWidget {
  const _CallTile(this.r);
  final CallRecord r;

  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    final sold = [if (r.mobileSale) 'Mobile', if (r.tvSale) 'TV', if (r.recontracted) 'Recontract'];
    final (label, color) = r.saleCompleted
        ? (sold.isEmpty ? 'Sale' : sold.join(' + '), AppColors.emerald)
        : r.declinedOffer
            ? ('Declined', AppColors.rose)
            : r.opportunity
                ? ('No offer', AppColors.amber)
                : ('Service', AppColors.slate);
    final note = [r.improveNext, r.wentWell].firstWhere((x) => x.isNotEmpty, orElse: () => '');
    return InkWell(
      onTap: () => showLogCall(context, existing: r),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: s.subtle, borderRadius: BorderRadius.circular(10)),
            child: Icon(r.category.icon, size: 18, color: s.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(r.category.label, style: context.text.titleSmall),
                const SizedBox(width: 8),
                Pill(label, color: color),
              ]),
              const SizedBox(height: 3),
              Text(
                '${DateFormat('EEE d MMM yyyy, HH:mm').format(r.timestamp)} · ${r.durationMinutes.toStringAsFixed(1)} min'
                '${r.improvementAreas.isNotEmpty ? ' · Improve: ${r.improvementAreas.map((a) => a.label).join(', ')}' : ''}',
                style: context.text.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (note.isNotEmpty)
                Text('“$note”', style: context.text.bodySmall?.copyWith(fontStyle: FontStyle.italic), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          Tooltip(
            message: 'Confidence',
            child: Row(children: [
              const Icon(Icons.bolt_rounded, size: 15, color: AppColors.amber),
              Text('${r.confidence}/5', style: context.text.bodySmall),
            ]),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: Icon(Icons.delete_outline, size: 18, color: s.muted),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete this call?'),
                  content: const Text('This can\'t be undone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                  ],
                ),
              );
              if (ok == true && context.mounted) StoreScope.of(context).delete(r.id);
            },
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── Coaching ───────────────────────────────

class CoachingPage extends StatelessWidget {
  const CoachingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final insights = buildInsights(store.records, store.anchor);
    final months = bucketize(store.records, Granularity.month).reversed.toList();
    final recentAreas = Metrics(inRange(store.records,
            const RangeFilter(RangePreset.last30).resolve(store.anchor, store.records)))
        .improvementAreas;
    final focusAreas = Metrics.ranked(recentAreas).take(3).map((e) => e.key).toList();
    if (focusAreas.isEmpty) focusAreas.addAll([SkillArea.discovery, SkillArea.explainingValue, SkillArea.objections]);

    return ListView(padding: pagePadding(context), children: [
      const PageHeader('Personal coaching', 'Rule-based insights from the last 30 days of your reflections'),
      ResponsiveGrid(minWidth: 340, children: [
        for (final i in insights) _InsightCard(i),
      ]),
      const SizedBox(height: 28),
      Text('Practice tips for your focus areas', style: context.text.titleLarge),
      const SizedBox(height: 4),
      Text('Based on the improvement areas you tag most often', style: context.text.bodySmall),
      const SizedBox(height: 14),
      ResponsiveGrid(minWidth: 300, children: [
        for (final a in focusAreas)
          Panel(
            title: a.label,
            trailing: Icon(a.icon, size: 18, color: AppColors.emerald),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final t in coachingTips[a]!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.check_circle, size: 14, color: AppColors.emerald)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t, style: context.text.bodyMedium)),
                  ]),
                ),
            ]),
          ),
      ]),
      const SizedBox(height: 28),
      Text('Monthly reviews', style: context.text.titleLarge),
      const SizedBox(height: 14),
      if (months.isEmpty) const EmptyState('No calls logged yet'),
      for (var i = 0; i < months.length; i++) ...[
        _MonthReview(months[i], i + 1 < months.length ? months[i + 1] : null),
        const SizedBox(height: 12),
      ],
    ]);
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard(this.i);
  final Insight i;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (i.kind) {
      InsightKind.strength => (AppColors.emerald, Icons.trending_up_rounded),
      InsightKind.focus => (AppColors.amber, Icons.center_focus_strong_outlined),
      InsightKind.info => (AppColors.sky, Icons.lightbulb_outline),
    };
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(i.title, style: context.text.titleSmall)),
        ]),
        const SizedBox(height: 8),
        Text(i.body, style: context.text.bodyMedium),
        const SizedBox(height: 10),
        Pill(i.evidence.label, color: AppColors.slate),
      ]),
    );
  }
}

class _MonthReview extends StatelessWidget {
  const _MonthReview(this.b, this.prev);
  final Bucket b;
  final Bucket? prev;

  @override
  Widget build(BuildContext context) {
    final m = b.metrics, p = prev?.metrics;
    final skills = <String, double?>{
      'Discovering needs': m.needsRate,
      'Explaining value': m.benefitsRate,
      'Handling objections': m.objectionAttemptRate,
      'Resolving issues': m.resolutionRate,
    }..removeWhere((_, v) => v == null);
    final strongest = skills.entries.isEmpty ? null : skills.entries.reduce((a, c) => c.value! > a.value! ? c : a);
    Widget stat(String l, String v, [String? d]) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: context.text.bodySmall),
          Text(v, style: context.text.titleMedium),
          if (d != null) Text(d, style: context.text.labelSmall),
        ]);
    return Panel(
      title: DateFormat('MMMM yyyy').format(b.start),
      subtitle: '${m.workingDays} working days',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 36, runSpacing: 14, children: [
          stat('Calls', '${m.calls}'),
          stat('Sales', '${m.sales}'),
          stat('Conversion', pct(m.conversion, 1), p == null ? null : ptsLabel(delta(m.conversion, p.conversion), '')),
          stat('Confidence', m.avgConfidence?.toStringAsFixed(1) ?? '—',
              p?.avgConfidence == null ? null : 'from ${p!.avgConfidence!.toStringAsFixed(1)}'),
          stat('Strongest skill', strongest?.key ?? '—', strongest == null ? null : pct(strongest.value)),
          stat('Top improvement area', m.topImprovementArea?.key.label ?? '—'),
          stat('Top objection', m.topDeclineReason?.key.label ?? '—'),
        ]),
        if (m.topImprovementArea != null) ...[
          const SizedBox(height: 14),
          Text('Suggested focus next month: ${coachingTips[m.topImprovementArea!.key]!.first}',
              style: context.text.bodyMedium?.copyWith(color: AppColors.emerald)),
        ],
      ]),
    );
  }
}

// ─────────────────────────────── Goals ───────────────────────────────

class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final active = store.goals.where((g) => g.status == GoalStatus.active).toList();
    final done = store.goals.where((g) => g.status != GoalStatus.active).toList();
    return ListView(padding: pagePadding(context), children: [
      PageHeader('Goals & development', 'Your own targets, measured on the last 30 days', actions: [
        FilledButton.icon(
          onPressed: () => _editGoal(context, null),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('New goal'),
        ),
      ]),
      if (active.isEmpty) const EmptyState('No active goals yet', icon: Icons.flag_outlined),
      ResponsiveGrid(minWidth: 360, children: [for (final g in active) _GoalCard(g)]),
      if (done.isNotEmpty) ...[
        const SizedBox(height: 28),
        Text('Completed & archived', style: context.text.titleLarge),
        const SizedBox(height: 14),
        ResponsiveGrid(minWidth: 360, children: [for (final g in done) _GoalCard(g)]),
      ],
    ]);
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.g);
  final Goal g;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.goalValue(g);
    final prog = store.goalProgress(g);
    String f(double x) => g.metric.unit == '%' ? '${x.toStringAsFixed(0)}%' : x.toStringAsFixed(1);
    return Panel(
      title: g.title,
      subtitle: g.metric.label,
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_horiz, size: 18),
        onSelected: (a) => switch (a) {
          'edit' => _editGoal(context, g),
          'complete' => store.upsertGoal(g.copyWith(status: GoalStatus.completed, completedAt: () => DateTime.now())),
          'archive' => store.upsertGoal(g.copyWith(status: GoalStatus.archived)),
          'reactivate' => store.upsertGoal(g.copyWith(status: GoalStatus.active, completedAt: () => null)),
          _ => store.deleteGoal(g.id),
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'edit', child: Text('Edit')),
          if (g.status == GoalStatus.active) ...[
            const PopupMenuItem(value: 'complete', child: Text('Mark complete')),
            const PopupMenuItem(value: 'archive', child: Text('Archive')),
          ] else
            const PopupMenuItem(value: 'reactivate', child: Text('Reactivate')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (g.description.isNotEmpty) ...[Text(g.description, style: context.text.bodySmall), const SizedBox(height: 12)],
        Row(children: [
          Text(v == null ? '—' : f(v), style: context.text.headlineSmall),
          const SizedBox(width: 8),
          Text('now · target ${f(g.target)}', style: context.text.bodySmall),
          const Spacer(),
          if (g.status == GoalStatus.completed) const Pill('Completed', icon: Icons.check),
          if (g.status == GoalStatus.archived) const Pill('Archived', color: AppColors.slate),
        ]),
        const SizedBox(height: 12),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: prog),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, p, _) => Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: p, minHeight: 8),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          for (final ms in [.25, .5, .75, 1.0]) ...[
            Icon(prog >= ms ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 14, color: prog >= ms ? AppColors.emerald : context.surfaces.muted),
            const SizedBox(width: 3),
            Text('${(ms * 100).round()}%', style: context.text.labelSmall),
            const SizedBox(width: 10),
          ],
          const Spacer(),
          Text('from ${f(g.baseline)}', style: context.text.labelSmall),
        ]),
      ]),
    );
  }
}

Future<void> _editGoal(BuildContext context, Goal? g) async {
  final store = StoreScope.of(context);
  final title = TextEditingController(text: g?.title ?? '');
  final desc = TextEditingController(text: g?.description ?? '');
  final base = TextEditingController(text: g?.baseline.toString() ?? '');
  final target = TextEditingController(text: g?.target.toString() ?? '');
  var metric = g?.metric ?? GoalMetric.conversionRate;
  var manual = g?.manualProgress ?? 0;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(g == null ? 'New goal' : 'Edit goal'),
        content: SizedBox(
          width: 440,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Goal')),
            const SizedBox(height: 10),
            TextField(controller: desc, decoration: const InputDecoration(labelText: 'Notes (optional)')),
            const SizedBox(height: 10),
            DropdownButtonFormField<GoalMetric>(
              initialValue: metric,
              decoration: const InputDecoration(labelText: 'Measured by'),
              items: [for (final m in GoalMetric.values) DropdownMenuItem(value: m, child: Text(m.label))],
              onChanged: (v) => set(() => metric = v!),
            ),
            const SizedBox(height: 10),
            if (metric == GoalMetric.manual) ...[
              Text('Self-assessed progress: ${manual.round()}%'),
              Slider(value: manual, max: 100, divisions: 20, onChanged: (v) => set(() => manual = v)),
            ] else
              Row(children: [
                Expanded(child: TextField(controller: base, decoration: InputDecoration(labelText: 'Starting point ${metric.unit}'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: target, decoration: InputDecoration(labelText: 'Target ${metric.unit}'))),
              ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (title.text.trim().isEmpty) return;
              final isManual = metric == GoalMetric.manual;
              store.upsertGoal(Goal(
                id: g?.id ?? 'g${DateTime.now().microsecondsSinceEpoch}',
                title: title.text.trim(),
                description: desc.text.trim(),
                metric: metric,
                baseline: isManual ? 0 : double.tryParse(base.text) ?? 0,
                target: isManual ? 100 : double.tryParse(target.text) ?? 0,
                manualProgress: manual,
                status: g?.status ?? GoalStatus.active,
                createdAt: g?.createdAt ?? DateTime.now(),
                completedAt: g?.completedAt,
              ));
              Navigator.pop(c);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

// ─────────────────────────────── Settings ───────────────────────────────

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<bool> _confirm(BuildContext context, String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continue')),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return ListView(padding: pagePadding(context), children: [
      const PageHeader('Settings', 'Appearance, data and privacy'),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(children: [
          Panel(
            title: 'Appearance',
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.computer), label: Text('System')),
              ],
              selected: {store.themeMode},
              onSelectionChanged: (s) => store.setTheme(s.first),
            ),
          ),
          const SizedBox(height: 16),
          const CloudPanel(),
          const SizedBox(height: 16),
          Panel(
            title: 'Data',
            subtitle: '${store.records.length} calls stored in this browser.',
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              OutlinedButton.icon(
                onPressed: () async {
                  if (await _confirm(context, 'Delete everything?',
                      'Permanently deletes every call and goal stored in this browser. Export a JSON backup first if you want to keep them.')) {
                    store.clearAll();
                  }
                },
                icon: Icon(Icons.delete_forever_outlined, size: 18, color: context.surfaces.negative),
                label: const Text('Delete all data'),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Panel(
            title: 'Privacy',
            child: Text(
              '• Data is stored in this browser. If you sign in to cloud sync, it is also stored in your own Supabase project, where only your account can read it.\n'
              '• This is a personal development tool, not a CRM. Never record customer names, phone or account numbers, '
              'addresses, payment details, or anything else that could identify a customer.\n'
              '• No call recordings, transcripts or confidential employer information.\n'
              '• This is an independent project and is not affiliated with EE or BT. All example packages and prices are illustrative.',
              style: context.text.bodyMedium?.copyWith(height: 1.6),
            ),
          ),
        ]),
      ),
    ]);
  }
}
