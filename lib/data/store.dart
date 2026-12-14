import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../logic/analytics.dart';
import '../models/call_record.dart';
import '../models/goal.dart';
import 'cloud.dart';

/// App state, persisted to browser localStorage via shared_preferences.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs) {
    _load();
    _authSub = Cloud.authChanges.listen((s) {
      if (s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.initialSession) {
        if (Cloud.signedIn) syncWithCloud();
      }
      notifyListeners();
    });
  }

  StreamSubscription<dynamic>? _authSub;
  bool syncing = false;
  String? syncError;
  DateTime? lastSynced;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  static const _kSyncedUser = 'synced_user_v1';
  static const _kDirty = 'cloud_dirty_v1';

  /// Pulls from Supabase and pushes local data. The first sync for a user on
  /// this device (or after a failed push) merges local + remote and uploads
  /// everything; otherwise Supabase is treated as the source of truth.
  Future<void> syncWithCloud() async {
    if (!Cloud.signedIn || syncing) return;
    syncing = true;
    syncError = null;
    notifyListeners();
    try {
      final uid = Cloud.user!.id;
      final remoteRecords = await Cloud.fetchRecords();
      final remoteGoals = await Cloud.fetchGoals();
      final merge = _prefs.getString(_kSyncedUser) != uid || (_prefs.getBool(_kDirty) ?? false);
      if (merge) {
        final rm = {for (final r in remoteRecords) r.id: r, for (final r in records) r.id: r};
        final gm = {for (final g in remoteGoals) g.id: g, for (final g in goals) g.id: g};
        records = rm.values.toList();
        goals = gm.values.toList();
        await Cloud.upsertRecords(records);
        await Cloud.upsertGoals(goals);
      } else {
        records = remoteRecords;
        goals = remoteGoals;
      }
      _sort();
      await _prefs.setString(_kSyncedUser, uid);
      await _prefs.setBool(_kDirty, false);
      lastSynced = DateTime.now();
    } catch (e) {
      syncError = e.toString();
    }
    syncing = false;
    await _save();
  }

  /// Runs a cloud write without blocking the UI; marks the cache dirty on failure.
  void _push(Future<void> Function() op) {
    if (!Cloud.signedIn) return;
    op().then((_) {
      if (syncError != null) {
        syncError = null;
        notifyListeners();
      }
    }).catchError((Object e) {
      syncError = e.toString();
      _prefs.setBool(_kDirty, true);
      notifyListeners();
    });
  }

  final SharedPreferences _prefs;
  List<CallRecord> records = [];
  List<Goal> goals = [];
  ThemeMode themeMode = ThemeMode.dark;

  static const _kRecords = 'records_v1';
  static const _kGoals = 'goals_v1';
  static const _kTheme = 'theme_v1';

  /// "Today" for relative date filters: now, or the latest logged call if
  /// nothing has been logged in the last 30 days (so a past year of history
  /// still shows under "7 days" / "30 days").
  DateTime get anchor {
    final now = DateTime.now();
    if (records.isEmpty) return now;
    final last = records.last.timestamp;
    return now.difference(last).inDays > 30 ? last : now;
  }

  void _load() {
    themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == _prefs.getString(_kTheme),
        orElse: () => ThemeMode.dark);
    final raw = _prefs.getString(_kRecords);
    if (raw == null) return;
    try {
      records = (jsonDecode(raw) as List)
          .map((e) => CallRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      goals = ((jsonDecode(_prefs.getString(_kGoals) ?? '[]')) as List)
          .map((e) => Goal.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      records = [];
    }
    _sort();
  }

  void _sort() => records.sort((a, b) => a.timestamp.compareTo(b.timestamp));

  Future<void> _save() async {
    notifyListeners();
    await _prefs.setString(
        _kRecords, jsonEncode(records.map((r) => r.toJson()).toList()));
    await _prefs.setString(
        _kGoals, jsonEncode(goals.map((g) => g.toJson()).toList()));
  }

  void setTheme(ThemeMode m) {
    themeMode = m;
    _prefs.setString(_kTheme, m.name);
    notifyListeners();
  }

  void upsert(CallRecord r) {
    records.removeWhere((x) => x.id == r.id);
    records.add(r);
    _sort();
    _save();
    _push(() => Cloud.upsertRecords([r]));
  }

  void delete(String id) {
    records.removeWhere((x) => x.id == id);
    _save();
    _push(() => Cloud.deleteRecord(id));
  }

  void upsertGoal(Goal g) {
    final i = goals.indexWhere((x) => x.id == g.id);
    i < 0 ? goals.add(g) : goals[i] = g;
    _save();
    _push(() => Cloud.upsertGoals([g]));
  }

  void deleteGoal(String id) {
    goals.removeWhere((g) => g.id == id);
    _save();
    _push(() => Cloud.deleteGoal(id));
  }

  void clearAll() {
    records = [];
    goals = [];
    _save();
    _push(Cloud.deleteAll);
  }

  /// Merges records from a JSON backup. Returns the number imported.
  int importJson(String raw) {
    final data = jsonDecode(raw);
    final list = data is Map ? data['records'] as List : data as List;
    final incoming = list
        .map((e) => CallRecord.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final ids = incoming.map((r) => r.id).toSet();
    records = [...records.where((r) => !ids.contains(r.id)), ...incoming];
    if (data is Map && data['goals'] is List) {
      goals = (data['goals'] as List)
          .map((e) => Goal.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    _sort();
    _save();
    final gs = List<Goal>.of(goals);
    _push(() async {
      await Cloud.upsertRecords(incoming);
      await Cloud.upsertGoals(gs);
    });
    return incoming.length;
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert({
        'app': 'CallProgress',
        'exportedAt': DateTime.now().toIso8601String(),
        'records': records.map((r) => r.toJson()).toList(),
        'goals': goals.map((g) => g.toJson()).toList(),
      });

  String exportCsv() {
    String esc(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
    final rows = [
      'timestamp,duration_min,category,transactions,mobile_sale,tv_sale,recontract_eligible,recontracted,previous_monthly,new_monthly,opportunity,offer_made,sale,issue_resolved,confidence,communication,needs_identified,benefits_explained,objections_attempted,decline_reason,improvement_areas,went_well,improve_next,recommended_price,original_price',
      for (final r in records)
        [
          r.timestamp.toIso8601String(),
          r.durationMinutes,
          r.category.label,
          r.transactions,
          r.mobileSale,
          r.tvSale,
          r.recontractEligible,
          r.recontracted,
          r.previousMonthly,
          r.newMonthly,
          r.opportunity,
          r.offerMade,
          r.saleCompleted,
          r.issueResolved,
          r.confidence,
          r.communication,
          r.identifiedNeeds,
          r.explainedBenefits,
          r.attemptedObjections,
          r.declineReason?.label,
          r.improvementAreas.map((a) => a.label).join('; '),
          r.wentWell,
          r.improveNext,
          r.upsell?.recommendedPrice,
          r.upsell?.originalPrice,
        ].map(esc).join(','),
    ];
    return rows.join('\n');
  }

  /// Current value of a goal's metric over the last 30 days.
  double? goalValue(Goal g) {
    if (g.metric == GoalMetric.manual) return g.manualProgress;
    final m = Metrics(inRange(
        records, const RangeFilter(RangePreset.last30).resolve(anchor, records)));
    double? pct(double? x) => x == null ? null : x * 100;
    return switch (g.metric) {
      GoalMetric.conversionRate => pct(m.conversion),
      GoalMetric.opportunityConversion => pct(m.opportunityConversion),
      GoalMetric.offerRate => pct(m.offerRate),
      GoalMetric.avgConfidence => m.avgConfidence,
      GoalMetric.objectionAttempts => pct(m.objectionAttemptRate),
      GoalMetric.needsDiscovery => pct(m.needsRate),
      GoalMetric.valueExplained => pct(m.benefitsRate),
      GoalMetric.reflectionsPerDay => m.reflectionsPerDay,
      GoalMetric.upsellAcceptance => pct(m.upsellRate),
      GoalMetric.mobileRate => pct(m.mobileRate),
      GoalMetric.tvRate => pct(m.tvRate),
      GoalMetric.enrich => pct(m.enrich),
      GoalMetric.recontractRate => pct(m.recontractRate),
      GoalMetric.transactionsPerCall => m.transactionsPerCall,
      GoalMetric.manual => g.manualProgress,
    };
  }

  /// 0–1 progress from baseline to target.
  double goalProgress(Goal g) {
    final v = goalValue(g);
    if (v == null || g.target == g.baseline) return 0;
    return ((v - g.baseline) / (g.target - g.baseline)).clamp(0.0, 1.0);
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
      : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
