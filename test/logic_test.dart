import 'package:callprogress/logic/analytics.dart';
import 'package:callprogress/logic/coaching.dart';
import 'package:callprogress/models/call_record.dart';
import 'package:flutter_test/flutter_test.dart';

CallRecord rec({bool opp = false, bool offer = false, bool sale = false, int conf = 3, DateTime? t}) => CallRecord(
      id: '${t ?? 0}$opp$offer$sale$conf',
      timestamp: t ?? DateTime(2026, 1, 5, 10),
      durationMinutes: 6,
      category: CallCategory.upgrade,
      opportunity: opp,
      offerMade: offer,
      saleCompleted: sale,
      issueResolved: true,
      confidence: conf,
      communication: 3,
    );

void main() {
  group('Metrics', () {
    test('empty dataset returns nulls, never divides by zero', () {
      final m = Metrics(const []);
      expect(m.calls, 0);
      expect(m.conversion, isNull);
      expect(m.opportunityConversion, isNull);
      expect(m.avgConfidence, isNull);
      expect(m.upsellRate, isNull);
      expect(m.topDeclineReason, isNull);
    });

    test('opportunity conversion is separate from call conversion', () {
      final m = Metrics([
        rec(),
        rec(),
        rec(opp: true, offer: true, sale: true),
        rec(opp: true, offer: true),
      ]);
      expect(m.conversion, .25);
      expect(m.opportunityConversion, .5);
      expect(m.offerRate, 1);
    });
  });

  test('upsell calculations', () {
    const u = UpsellDetails(budget: 20, originalPrice: 20, recommendedPrice: 23, accepted: true);
    expect(u.monthlyDifference, 3);
    expect(u.annualDifference, 36);
    expect(u.additionalMonthlyValue, 3);
    expect(u.overBudget, 3);
  });

  test('CallRecord JSON round-trip', () {
    final r = rec(opp: true, offer: true).copyWith(
      declineReason: () => DeclineReason.price,
      improvementAreas: [SkillArea.objections],
      upsell: () => const UpsellDetails(originalPrice: 20, recommendedPrice: 23),
    );
    final back = CallRecord.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
  });

  test('range filters and previous period', () {
    final anchor = DateTime(2025, 12, 31, 15);
    final r7 = const RangeFilter(RangePreset.last7).resolve(anchor, const []);
    expect(r7.days, 7);
    expect(r7.contains(anchor), isTrue);
    expect(r7.previous.end, r7.start);
    const month = RangeFilter(RangePreset.month);
    final dec = month.resolve(anchor, const []);
    expect(month.previousOf(dec).start, DateTime(2025, 11));
  });

  test('sales KPI metrics', () {
    final m = Metrics([
      rec().copyWith(mobileSale: true, transactions: 2, recontractEligible: true, recontracted: true,
          previousMonthly: () => 20, newMonthly: () => 24),
      rec().copyWith(recontractEligible: true),
      rec(),
      rec().copyWith(tvSale: true, transactions: 1),
    ]);
    expect(m.mobileRate, .25);
    expect(m.tvRate, .25);
    expect(m.recontractRate, .5);
    expect(m.enrich, closeTo(1.2, 1e-9));
    expect(m.transactionsPerCall, .75);
  });

  test('coaching handles empty data and finds patterns in logged calls', () {
    expect(buildInsights(const [], DateTime(2026)).single.kind, InsightKind.info);
    final day = DateTime(2026, 3, 10, 10);
    final calls = [
      for (var i = 0; i < 12; i++)
        rec(opp: true, offer: true, sale: i % 4 == 0, t: day.add(Duration(hours: i)))
            .copyWith(declineReason: () => i % 4 == 0 ? null : DeclineReason.price),
    ];
    final insights = buildInsights(calls, day.add(const Duration(days: 1)));
    expect(insights.any((i) => i.title.contains('Price')), isTrue);
  });
}
