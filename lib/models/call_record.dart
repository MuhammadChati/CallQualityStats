import 'package:material_ui/material_ui.dart';

/// Call categories. Labels are generic customer-service categories and do not
/// reflect any employer's internal taxonomy.
enum CallCategory {
  general('General service', Icons.support_agent_rounded),
  billing('Billing', Icons.receipt_long_rounded),
  technical('Tech support', Icons.build_circle_outlined),
  upgrade('Upgrade', Icons.trending_up_rounded),
  retention('Retention', Icons.favorite_border_rounded),
  newSale('New sale', Icons.sell_outlined),
  account('Account', Icons.manage_accounts_outlined),
  other('Other', Icons.more_horiz_rounded);

  const CallCategory(this.label, this.icon);
  final String label;
  final IconData icon;

  static CallCategory parse(String? s) =>
      values.firstWhere((v) => v.name == s, orElse: () => other);
}

/// Why an offer was declined.
enum DeclineReason {
  price('Price / affordability'),
  noValue('Didn\'t see the value'),
  noNeed('Didn\'t need it'),
  poorExplanation('Insufficient explanation'),
  commitment('Existing commitment'),
  moreTime('Wanted more time'),
  myConfidence('My confidence / approach'),
  other('Other');

  const DeclineReason(this.label);
  final String label;

  static DeclineReason? parse(String? s) =>
      s == null ? null : values.where((v) => v.name == s).firstOrNull;
}

/// Self-identified improvement areas (quick-select chips).
enum SkillArea {
  explainingValue('Explaining value', Icons.diamond_outlined),
  objections('Objection handling', Icons.shield_outlined),
  confidence('Confidence', Icons.bolt_rounded),
  listening('Active listening', Icons.hearing_rounded),
  discovery('Needs discovery', Icons.search_rounded),
  closing('Closing', Icons.handshake_outlined),
  productKnowledge('Product knowledge', Icons.menu_book_rounded),
  rapport('Building rapport', Icons.emoji_people_rounded);

  const SkillArea(this.label, this.icon);
  final String label;
  final IconData icon;

  static SkillArea? parse(String s) =>
      values.where((v) => v.name == s).firstOrNull;
}

/// Optional upsell / recommendation details. All prices are whatever the
/// advisor enters; example values in the app are illustrative only.
@immutable
class UpsellDetails {
  const UpsellDetails({
    this.budget,
    this.originalPrice,
    this.recommendedPrice,
    this.benefit,
    this.suitable,
    this.explainedValue,
    this.accepted,
  });

  final double? budget;
  final double? originalPrice;
  final double? recommendedPrice;
  final String? benefit;
  final bool? suitable;
  final bool? explainedValue;
  final bool? accepted;

  /// Monthly price difference between the recommended and original package.
  double? get monthlyDifference =>
      (recommendedPrice != null && originalPrice != null)
          ? recommendedPrice! - originalPrice!
          : null;

  double? get annualDifference =>
      monthlyDifference == null ? null : monthlyDifference! * 12;

  /// Extra monthly value generated (only when the customer accepted).
  double get additionalMonthlyValue =>
      accepted == true ? (monthlyDifference ?? 0).clamp(0, double.infinity) : 0;

  /// How far above the stated budget the recommendation sits.
  double? get overBudget => (recommendedPrice != null && budget != null)
      ? recommendedPrice! - budget!
      : null;

  bool get isEmpty =>
      budget == null &&
      originalPrice == null &&
      recommendedPrice == null &&
      (benefit == null || benefit!.isEmpty);

  Map<String, dynamic> toJson() => {
        'budget': budget,
        'originalPrice': originalPrice,
        'recommendedPrice': recommendedPrice,
        'benefit': benefit,
        'suitable': suitable,
        'explainedValue': explainedValue,
        'accepted': accepted,
      };

  factory UpsellDetails.fromJson(Map<String, dynamic> j) => UpsellDetails(
        budget: (j['budget'] as num?)?.toDouble(),
        originalPrice: (j['originalPrice'] as num?)?.toDouble(),
        recommendedPrice: (j['recommendedPrice'] as num?)?.toDouble(),
        benefit: j['benefit'] as String?,
        suitable: j['suitable'] as bool?,
        explainedValue: j['explainedValue'] as bool?,
        accepted: j['accepted'] as bool?,
      );
}

/// A single self-reflection on a completed call.
///
/// Deliberately contains NO customer-identifying fields.
@immutable
class CallRecord {
  const CallRecord({
    required this.id,
    required this.timestamp,
    required this.durationMinutes,
    required this.category,
    required this.opportunity,
    required this.offerMade,
    required this.saleCompleted,
    required this.issueResolved,
    required this.confidence,
    required this.communication,
    this.identifiedNeeds,
    this.explainedBenefits,
    this.attemptedObjections,
    this.noSaleWasRight = false,
    this.declineReason,
    this.improvementAreas = const [],
    this.wentWell = '',
    this.improveNext = '',
    this.upsell,
    this.transactions = 0,
    this.mobileSale = false,
    this.tvSale = false,
    this.recontractEligible = false,
    this.recontracted = false,
    this.previousMonthly,
    this.newMonthly,
  });

  final String id;
  final DateTime timestamp;
  final double durationMinutes;
  final CallCategory category;

  /// Was there a genuine, suitable sales opportunity?
  final bool opportunity;
  final bool offerMade;
  final bool saleCompleted;
  final bool issueResolved;

  /// 1–5 self ratings.
  final int confidence;
  final int communication;

  final bool? identifiedNeeds;
  final bool? explainedBenefits;
  final bool? attemptedObjections;

  /// The advisor judged that not selling was the right outcome for the customer.
  final bool noSaleWasRight;
  final DeclineReason? declineReason;
  final List<SkillArea> improvementAreas;
  final String wentWell;
  final String improveNext;
  final UpsellDetails? upsell;

  /// Number of transactions completed on the call (sales + account changes).
  final int transactions;
  final bool mobileSale;
  final bool tvSale;

  /// Customer was eligible to recontract, and whether they did.
  final bool recontractEligible;
  final bool recontracted;

  /// Monthly bill before / after a recontract, used for the enrich %.
  final double? previousMonthly;
  final double? newMonthly;

  bool get hasReflection =>
      wentWell.trim().isNotEmpty ||
      improveNext.trim().isNotEmpty ||
      improvementAreas.isNotEmpty;

  bool get isUpsellAttempt =>
      upsell != null && upsell!.recommendedPrice != null && offerMade;

  bool get declinedOffer => offerMade && !saleCompleted;

  DateTime get day => DateTime(timestamp.year, timestamp.month, timestamp.day);

  CallRecord copyWith({
    DateTime? timestamp,
    double? durationMinutes,
    CallCategory? category,
    bool? opportunity,
    bool? offerMade,
    bool? saleCompleted,
    bool? issueResolved,
    int? confidence,
    int? communication,
    bool? Function()? identifiedNeeds,
    bool? Function()? explainedBenefits,
    bool? Function()? attemptedObjections,
    bool? noSaleWasRight,
    DeclineReason? Function()? declineReason,
    List<SkillArea>? improvementAreas,
    String? wentWell,
    String? improveNext,
    UpsellDetails? Function()? upsell,
    int? transactions,
    bool? mobileSale,
    bool? tvSale,
    bool? recontractEligible,
    bool? recontracted,
    double? Function()? previousMonthly,
    double? Function()? newMonthly,
  }) =>
      CallRecord(
        id: id,
        timestamp: timestamp ?? this.timestamp,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        category: category ?? this.category,
        opportunity: opportunity ?? this.opportunity,
        offerMade: offerMade ?? this.offerMade,
        saleCompleted: saleCompleted ?? this.saleCompleted,
        issueResolved: issueResolved ?? this.issueResolved,
        confidence: confidence ?? this.confidence,
        communication: communication ?? this.communication,
        identifiedNeeds:
            identifiedNeeds != null ? identifiedNeeds() : this.identifiedNeeds,
        explainedBenefits: explainedBenefits != null
            ? explainedBenefits()
            : this.explainedBenefits,
        attemptedObjections: attemptedObjections != null
            ? attemptedObjections()
            : this.attemptedObjections,
        noSaleWasRight: noSaleWasRight ?? this.noSaleWasRight,
        declineReason:
            declineReason != null ? declineReason() : this.declineReason,
        improvementAreas: improvementAreas ?? this.improvementAreas,
        wentWell: wentWell ?? this.wentWell,
        improveNext: improveNext ?? this.improveNext,
        upsell: upsell != null ? upsell() : this.upsell,
        transactions: transactions ?? this.transactions,
        mobileSale: mobileSale ?? this.mobileSale,
        tvSale: tvSale ?? this.tvSale,
        recontractEligible: recontractEligible ?? this.recontractEligible,
        recontracted: recontracted ?? this.recontracted,
        previousMonthly: previousMonthly != null ? previousMonthly() : this.previousMonthly,
        newMonthly: newMonthly != null ? newMonthly() : this.newMonthly,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'durationMinutes': durationMinutes,
        'category': category.name,
        'opportunity': opportunity,
        'offerMade': offerMade,
        'saleCompleted': saleCompleted,
        'issueResolved': issueResolved,
        'confidence': confidence,
        'communication': communication,
        'identifiedNeeds': identifiedNeeds,
        'explainedBenefits': explainedBenefits,
        'attemptedObjections': attemptedObjections,
        'noSaleWasRight': noSaleWasRight,
        'declineReason': declineReason?.name,
        'improvementAreas': improvementAreas.map((e) => e.name).toList(),
        'wentWell': wentWell,
        'improveNext': improveNext,
        if (upsell != null) 'upsell': upsell!.toJson(),
        'transactions': transactions,
        'mobileSale': mobileSale,
        'tvSale': tvSale,
        'recontractEligible': recontractEligible,
        'recontracted': recontracted,
        'previousMonthly': previousMonthly,
        'newMonthly': newMonthly,
      };

  factory CallRecord.fromJson(Map<String, dynamic> j) => CallRecord(
        id: j['id'] as String,
        timestamp: DateTime.parse(j['timestamp'] as String),
        durationMinutes: (j['durationMinutes'] as num?)?.toDouble() ?? 0,
        category: CallCategory.parse(j['category'] as String?),
        opportunity: j['opportunity'] as bool? ?? false,
        offerMade: j['offerMade'] as bool? ?? false,
        saleCompleted: j['saleCompleted'] as bool? ?? false,
        issueResolved: j['issueResolved'] as bool? ?? true,
        confidence: ((j['confidence'] as num?)?.toInt() ?? 3).clamp(1, 5),
        communication: ((j['communication'] as num?)?.toInt() ?? 3).clamp(1, 5),
        identifiedNeeds: j['identifiedNeeds'] as bool?,
        explainedBenefits: j['explainedBenefits'] as bool?,
        attemptedObjections: j['attemptedObjections'] as bool?,
        noSaleWasRight: j['noSaleWasRight'] as bool? ?? false,
        declineReason: DeclineReason.parse(j['declineReason'] as String?),
        improvementAreas: ((j['improvementAreas'] as List?) ?? const [])
            .map((e) => SkillArea.parse(e as String))
            .whereType<SkillArea>()
            .toList(),
        wentWell: j['wentWell'] as String? ?? '',
        improveNext: j['improveNext'] as String? ?? '',
        upsell: j['upsell'] == null
            ? null
            : UpsellDetails.fromJson(
                Map<String, dynamic>.from(j['upsell'] as Map)),
        transactions: (j['transactions'] as num?)?.toInt() ?? 0,
        mobileSale: j['mobileSale'] as bool? ?? false,
        tvSale: j['tvSale'] as bool? ?? false,
        recontractEligible: j['recontractEligible'] as bool? ?? false,
        recontracted: j['recontracted'] as bool? ?? false,
        previousMonthly: (j['previousMonthly'] as num?)?.toDouble(),
        newMonthly: (j['newMonthly'] as num?)?.toDouble(),
      );
}
