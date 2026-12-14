import '../models/call_record.dart';

/// Safe ratio: returns null instead of dividing by zero.
double? ratio(num part, num whole) => whole == 0 ? null : part / whole;

double? mean(Iterable<num> xs) {
  var n = 0;
  num total = 0;
  for (final x in xs) {
    n++;
    total += x;
  }
  return n == 0 ? null : total / n;
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday of the week containing [d].
DateTime weekStart(DateTime d) =>
    dayOf(d).subtract(Duration(days: d.weekday - DateTime.monday));

DateTime monthStart(DateTime d) => DateTime(d.year, d.month);

/// Half-open interval [start, end).
class DateRange {
  const DateRange(this.start, this.end);
  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  Duration get length => end.difference(start);
  int get days => (length.inHours / 24).round();

  /// The equal-length period immediately before this one.
  DateRange get previous => DateRange(start.subtract(length), start);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;
  @override
  int get hashCode => Object.hash(start, end);
}

enum RangePreset {
  today('Today'),
  last7('7 days'),
  last30('30 days'),
  month('Month'),
  all('All time'),
  custom('Custom');

  const RangePreset(this.label);
  final String label;
}

/// A user-selected filter, resolved against an "anchor" date (normally now;
/// for an older history, the latest logged call so relative ranges stay useful).
class RangeFilter {
  const RangeFilter(this.preset, {this.month, this.custom});
  final RangePreset preset;
  final DateTime? month;
  final DateRange? custom;

  DateRange resolve(DateTime anchor, List<CallRecord> records) {
    final tomorrow = dayOf(anchor).add(const Duration(days: 1));
    switch (preset) {
      case RangePreset.today:
        return DateRange(dayOf(anchor), tomorrow);
      case RangePreset.last7:
        return DateRange(tomorrow.subtract(const Duration(days: 7)), tomorrow);
      case RangePreset.last30:
        return DateRange(tomorrow.subtract(const Duration(days: 30)), tomorrow);
      case RangePreset.month:
        final m = month ?? monthStart(anchor);
        return DateRange(m, DateTime(m.year, m.month + 1));
      case RangePreset.custom:
        return custom ?? DateRange(dayOf(anchor), tomorrow);
      case RangePreset.all:
        if (records.isEmpty) return DateRange(dayOf(anchor), tomorrow);
        var first = records.first.timestamp;
        var last = records.first.timestamp;
        for (final r in records) {
          if (r.timestamp.isBefore(first)) first = r.timestamp;
          if (r.timestamp.isAfter(last)) last = r.timestamp;
        }
        return DateRange(dayOf(first), dayOf(last).add(const Duration(days: 1)));
    }
  }

  /// For "month" the previous period is the previous calendar month.
  DateRange previousOf(DateRange r) {
    if (preset == RangePreset.month) {
      return DateRange(DateTime(r.start.year, r.start.month - 1), r.start);
    }
    return r.previous;
  }
}

List<CallRecord> inRange(List<CallRecord> records, DateRange range) =>
    records.where((r) => range.contains(r.timestamp)).toList();

/// Aggregate statistics for a set of call records.
class Metrics {
  Metrics(List<CallRecord> records) : _r = records {
    for (final r in records) {
      totalDuration += r.durationMinutes;
      if (r.saleCompleted) sales++;
      if (r.opportunity) {
        opportunities++;
        if (r.saleCompleted) opportunitySales++;
        if (r.offerMade) offersOnOpportunities++;
        if (r.identifiedNeeds != null) {
          needsAsked++;
          if (r.identifiedNeeds!) needsIdentified++;
        }
      }
      if (r.offerMade) {
        offers++;
        if (r.explainedBenefits != null) {
          benefitsAsked++;
          if (r.explainedBenefits!) benefitsExplained++;
        }
      }
      if (r.declinedOffer) {
        declined++;
        if (r.declineReason != null) {
          declineReasons.update(r.declineReason!, (v) => v + 1,
              ifAbsent: () => 1);
        }
      }
      if (r.attemptedObjections != null && r.offerMade) {
        objectionAsked++;
        if (r.attemptedObjections!) {
          objectionsAttempted++;
          if (r.saleCompleted) objectionWins++;
        }
      }
      if (r.issueResolved) resolved++;
      if (r.noSaleWasRight) noSaleRight++;
      if (r.hasReflection) reflections++;
      for (final a in r.improvementAreas) {
        improvementAreas.update(a, (v) => v + 1, ifAbsent: () => 1);
      }
      if (r.isUpsellAttempt) {
        upsellAttempts++;
        if (r.upsell!.accepted == true) {
          upsellAccepted++;
          upsellMonthlyValue += r.upsell!.additionalMonthlyValue;
        }
      }
      transactions += r.transactions;
      if (r.mobileSale) mobileSales++;
      if (r.tvSale) tvSales++;
      if (r.recontractEligible) {
        recontractEligible++;
        if (r.recontracted) recontracts++;
      }
      if (r.recontracted && r.previousMonthly != null && r.newMonthly != null && r.previousMonthly! > 0) {
        enrichOld += r.previousMonthly!;
        enrichNew += r.newMonthly!;
      }
      confidenceTotal += r.confidence;
      communicationTotal += r.communication;
      days.add(r.day);
    }
  }

  final List<CallRecord> _r;
  List<CallRecord> get records => _r;

  int get calls => _r.length;
  int sales = 0;
  int opportunities = 0;
  int opportunitySales = 0;
  int offers = 0;
  int offersOnOpportunities = 0;
  int declined = 0;
  int resolved = 0;
  int noSaleRight = 0;
  int reflections = 0;
  int needsAsked = 0, needsIdentified = 0;
  int benefitsAsked = 0, benefitsExplained = 0;
  int objectionAsked = 0, objectionsAttempted = 0, objectionWins = 0;
  int upsellAttempts = 0, upsellAccepted = 0;
  double upsellMonthlyValue = 0;
  double totalDuration = 0;
  int confidenceTotal = 0, communicationTotal = 0;
  int transactions = 0, mobileSales = 0, tvSales = 0;
  int recontractEligible = 0, recontracts = 0;
  double enrichOld = 0, enrichNew = 0;
  final Set<DateTime> days = {};
  final Map<DeclineReason, int> declineReasons = {};
  final Map<SkillArea, int> improvementAreas = {};

  int get workingDays => days.length;

  /// Calls → sales (every call, including pure service calls).
  double? get conversion => ratio(sales, calls);

  /// Genuine opportunities → sales. The fairer sales measure.
  double? get opportunityConversion => ratio(opportunitySales, opportunities);
  double? get opportunityRate => ratio(opportunities, calls);
  double? get offerRate => ratio(offersOnOpportunities, opportunities);
  double? get offerSuccess => ratio(sales, offers);
  double? get avgDuration => ratio(totalDuration, calls);
  double? get avgConfidence => ratio(confidenceTotal, calls);
  double? get avgCommunication => ratio(communicationTotal, calls);
  double? get resolutionRate => ratio(resolved, calls);
  double? get needsRate => ratio(needsIdentified, needsAsked);
  double? get benefitsRate => ratio(benefitsExplained, benefitsAsked);
  double? get objectionAttemptRate => ratio(objectionsAttempted, objectionAsked);
  double? get objectionWinRate => ratio(objectionWins, objectionsAttempted);
  double? get upsellRate => ratio(upsellAccepted, upsellAttempts);
  double? get reflectionsPerDay => ratio(reflections, workingDays);

  double? get transactionsPerCall => ratio(transactions, calls);
  double? get mobileRate => ratio(mobileSales, calls);
  double? get tvRate => ratio(tvSales, calls);
  double? get recontractRate => ratio(recontracts, recontractEligible);

  /// New monthly value as a proportion of previous value on recontracts
  /// (1.22 = 122%).
  double? get enrich => ratio(enrichNew, enrichOld);

  MapEntry<DeclineReason, int>? get topDeclineReason =>
      _top(declineReasons);
  MapEntry<SkillArea, int>? get topImprovementArea => _top(improvementAreas);

  static MapEntry<K, int>? _top<K>(Map<K, int> m) {
    if (m.isEmpty) return null;
    return m.entries.reduce((a, b) => b.value > a.value ? b : a);
  }

  /// Entries sorted by frequency, descending.
  static List<MapEntry<K, int>> ranked<K>(Map<K, int> m) =>
      m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

enum Granularity { day, week, month }

class Bucket {
  Bucket(this.start, this.records) : metrics = Metrics(records);
  final DateTime start;
  final List<CallRecord> records;
  final Metrics metrics;
}

Granularity autoGranularity(DateRange range) {
  if (range.days <= 31) return Granularity.day;
  if (range.days <= 190) return Granularity.week;
  return Granularity.month;
}

DateTime bucketKey(DateTime t, Granularity g) => switch (g) {
      Granularity.day => dayOf(t),
      Granularity.week => weekStart(t),
      Granularity.month => monthStart(t),
    };

/// Groups records into chronological buckets. Daily buckets skip days with no
/// calls (non-working days) so charts aren't dominated by zeros.
List<Bucket> bucketize(List<CallRecord> records, Granularity g) {
  final map = <DateTime, List<CallRecord>>{};
  for (final r in records) {
    map.putIfAbsent(bucketKey(r.timestamp, g), () => []).add(r);
  }
  final keys = map.keys.toList()..sort();
  return [for (final k in keys) Bucket(k, map[k]!)];
}

/// Difference helper for "vs previous period" displays.
double? delta(double? current, double? previous) =>
    (current == null || previous == null) ? null : current - previous;
