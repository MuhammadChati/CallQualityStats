import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/call_record.dart';
import '../models/goal.dart';

/// Supabase connection details, passed at build time:
///   flutter run -d chrome --dart-define-from-file=supabase.json
/// SUPABASE_ANON_KEY takes the publishable (or legacy anon) key, which is
/// designed to be public; row-level security protects the data.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// Thin wrapper around the Supabase tables. All methods are no-ops when
/// Supabase isn't configured or nobody is signed in.
class Cloud {
  Cloud._();

  static bool get configured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  static bool _ready = false;

  static Future<void> init() async {
    if (!configured || _ready) return;
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseAnonKey);
    _ready = true;
  }

  static SupabaseClient? get _db => _ready ? Supabase.instance.client : null;
  static User? get user => _db?.auth.currentUser;
  static bool get signedIn => user != null;
  static Stream<AuthState> get authChanges =>
      _db?.auth.onAuthStateChange ?? const Stream.empty();

  static Future<void> signIn(String email, String password) =>
      _db!.auth.signInWithPassword(email: email, password: password);

  /// Returns true if the account needs email confirmation before signing in.
  static Future<bool> signUp(String email, String password) async {
    final res = await _db!.auth.signUp(email: email, password: password);
    return res.session == null;
  }

  static Future<void> signOut() => _db!.auth.signOut();

  static Future<List<CallRecord>> fetchRecords() async {
    final out = <CallRecord>[];
    const page = 1000;
    for (var from = 0;; from += page) {
      final rows = await _db!.from('call_records').select('data').order('called_at').range(from, from + page - 1);
      out.addAll(rows.map((r) => CallRecord.fromJson(Map<String, dynamic>.from(r['data'] as Map))));
      if (rows.length < page) break;
    }
    return out;
  }

  static Future<List<Goal>> fetchGoals() async {
    final rows = await _db!.from('goals').select('data');
    return rows.map((r) => Goal.fromJson(Map<String, dynamic>.from(r['data'] as Map))).toList();
  }

  static Map<String, dynamic> _row(CallRecord r) => {
        'id': r.id,
        'called_at': r.timestamp.toUtc().toIso8601String(),
        'data': r.toJson(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  static Future<void> upsertRecords(List<CallRecord> rs) async {
    if (!signedIn || rs.isEmpty) return;
    for (var i = 0; i < rs.length; i += 500) {
      await _db!.from('call_records').upsert(rs.skip(i).take(500).map(_row).toList());
    }
  }

  static Future<void> deleteRecord(String id) async {
    if (!signedIn) return;
    await _db!.from('call_records').delete().eq('id', id);
  }

  static Future<void> deleteRecords(List<String> ids) async {
    if (!signedIn) return;
    for (var i = 0; i < ids.length; i += 200) {
      await _db!.from('call_records').delete().inFilter('id', ids.skip(i).take(200).toList());
    }
  }

  static Future<void> deleteGoals(List<String> ids) async {
    if (!signedIn || ids.isEmpty) return;
    await _db!.from('goals').delete().inFilter('id', ids);
  }

  static Future<void> upsertGoals(List<Goal> gs) async {
    if (!signedIn || gs.isEmpty) return;
    await _db!.from('goals').upsert([
      for (final g in gs)
        {'id': g.id, 'data': g.toJson(), 'updated_at': DateTime.now().toUtc().toIso8601String()}
    ]);
  }

  static Future<void> deleteGoal(String id) async {
    if (!signedIn) return;
    await _db!.from('goals').delete().eq('id', id);
  }

  /// Deletes every row belonging to the signed-in user (RLS scopes it).
  static Future<void> deleteAll() async {
    if (!signedIn) return;
    final uid = user!.id;
    await _db!.from('call_records').delete().eq('user_id', uid);
    await _db!.from('goals').delete().eq('user_id', uid);
  }
}
