import '../models/call_record.dart';
import 'analytics.dart';

enum InsightKind { strength, focus, info }

/// How strong the evidence is — shown on every insight so self-reports and
/// correlations aren't mistaken for proven causes.
enum Evidence {
  selfReported('Self-reported'),
  trend('Trend vs previous period'),
  association('Association, not proof of cause');

  const Evidence(this.label);
  final String label;
}

class Insight {
  const Insight(this.kind, this.title, this.body, this.evidence);
  final InsightKind kind;
  final String title;
  final String body;
  final Evidence evidence;
}

String pct(double? x, [int dp = 0]) =>
    x == null ? '—' : '${(x * 100).toStringAsFixed(dp)}%';

/// Rule-based coaching. Compares the last 30 days with the 30 before.
List<Insight> buildInsights(List<CallRecord> all, DateTime anchor) {
  final range = const RangeFilter(RangePreset.last30).resolve(anchor, all);
  final cur = Metrics(inRange(all, range));
  final prev = Metrics(inRange(all, range.previous));
  final out = <Insight>[];
  if (cur.calls < 5) {
    return [
      const Insight(InsightKind.info, 'Log a few more calls',
          'Insights appear once you have at least 5 calls in the last 30 days.',
          Evidence.selfReported)
    ];
  }

  final top = cur.topDeclineReason;
  if (top != null) {
    final tip = switch (top.key) {
      DeclineReason.price =>
        'Explain the practical benefit before the monthly difference, and check budget early.',
      DeclineReason.noValue || DeclineReason.poorExplanation =>
        'Link each benefit to something the customer told you ("you said you stream a lot, so…").',
      DeclineReason.myConfidence =>
        'Rehearse one clear recommendation sentence and ask for the decision directly.',
      DeclineReason.noNeed =>
        'That can be the right outcome — keep checking need before offering.',
      _ => 'Review how you respond at this point and prepare one go-to reply.',
    };
    out.add(Insight(
        InsightKind.focus,
        '"${top.key.label}" is your most recorded sales barrier',
        '${top.value} of ${cur.declined} declined offers. $tip',
        Evidence.selfReported));
  }

  final dc = delta(cur.avgConfidence, prev.avgConfidence);
  if (dc != null && dc.abs() >= .15) {
    out.add(Insight(
        dc > 0 ? InsightKind.strength : InsightKind.focus,
        dc > 0
            ? 'Your confidence is rising'
            : 'Confidence has dipped recently',
        'Average ${cur.avgConfidence!.toStringAsFixed(1)} / 5 vs '
            '${prev.avgConfidence!.toStringAsFixed(1)} the previous 30 days.',
        Evidence.trend));
  }

  if ((cur.offerRate ?? 1) < .6 && cur.opportunities >= 5) {
    out.add(Insight(
        InsightKind.focus,
        'You spot opportunities but often don\'t make an offer',
        'Offer made on ${pct(cur.offerRate)} of ${cur.opportunities} opportunities. '
            'Where it suits the customer, a simple recommendation is worth trying.',
        Evidence.selfReported));
  }

  final dn = delta(cur.needsRate, prev.needsRate);
  if (dn != null && dn > .05) {
    out.add(Insight(InsightKind.strength, 'You\'re improving at discovering needs',
        'Needs identified on ${pct(cur.needsRate)} of opportunities, up from ${pct(prev.needsRate)}.',
        Evidence.trend));
  }

  // Association: benefits explained vs not.
  final offers = cur.records.where((r) => r.offerMade && r.explainedBenefits != null);
  final yes = Metrics(offers.where((r) => r.explainedBenefits!).toList());
  final no = Metrics(offers.where((r) => !r.explainedBenefits!).toList());
  if (yes.calls >= 5 && no.calls >= 5 && (yes.offerSuccess ?? 0) > (no.offerSuccess ?? 0)) {
    out.add(Insight(
        InsightKind.info,
        'Offers where you explained benefits closed more often',
        '${pct(yes.offerSuccess)} vs ${pct(no.offerSuccess)} without. '
            'Other factors may be involved, but it\'s worth leaning into.',
        Evidence.association));
  }

  if (cur.noSaleRight > 0) {
    out.add(Insight(InsightKind.strength, 'Ethical selling',
        '${cur.noSaleRight} calls where you judged not selling was right for the customer. That builds trust.',
        Evidence.selfReported));
  }

  final dconv = delta(cur.conversion, prev.conversion);
  if (dconv != null && dconv.abs() >= .03) {
    out.add(Insight(
        dconv > 0 ? InsightKind.strength : InsightKind.focus,
        'Conversion ${dconv > 0 ? 'up' : 'down'} ${(dconv.abs() * 100).toStringAsFixed(1)} pts',
        '${pct(cur.conversion, 1)} of calls ended in a sale vs ${pct(prev.conversion, 1)} previously.',
        Evidence.trend));
  }
  return out;
}

/// Practical coaching tips per skill area.
const coachingTips = <SkillArea, List<String>>{
  SkillArea.listening: [
    'Let the customer finish, then summarise back what you heard.',
    'Note one keyword they use and reuse it in your recommendation.',
  ],
  SkillArea.discovery: [
    'Ask open questions: "How do you mostly use your phone / broadband?"',
    'Ask about budget before recommending, not after.',
  ],
  SkillArea.rapport: [
    'Use their situation, not a script: acknowledge the reason they called.',
    'Fix their original issue first — trust makes recommendations land.',
  ],
  SkillArea.explainingValue: [
    'Benefit first, price second: "You\'d get X, which means Y for you."',
    'Frame the difference: £3 a month ≈ 10p a day for the extra benefit.',
  ],
  SkillArea.objections: [
    'Acknowledge → ask → answer: "That\'s fair. Is it the monthly cost or the total?"',
    'Have a lower-cost alternative ready instead of giving up.',
  ],
  SkillArea.closing: [
    'Summarise what they get, then ask a direct question: "Shall I set that up?"',
    'Silence after the question is fine — let them decide.',
  ],
  SkillArea.productKnowledge: [
    'Pick one product a week and learn its three main benefits.',
    'Keep a personal cheat-sheet (no customer data) of common comparisons.',
  ],
  SkillArea.confidence: [
    'Recommend, don\'t apologise: drop "sorry, just to mention…".',
    'Practise your recommendation sentence out loud before shifts.',
  ],
};
