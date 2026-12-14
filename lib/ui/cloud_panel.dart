import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/cloud.dart';
import '../data/store.dart';
import '../theme/app_theme.dart';
import 'widgets.dart';

/// Settings panel for Supabase sign-in and sync status.
class CloudPanel extends StatefulWidget {
  const CloudPanel({super.key});
  @override
  State<CloudPanel> createState() => _CloudPanelState();
}

class _CloudPanelState extends State<CloudPanel> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? message;

  Future<void> _run(Future<void> Function() op) async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await op();
    } on AuthException catch (e) {
      message = e.message;
    } catch (e) {
      message = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (!Cloud.configured) {
      return Panel(
        title: 'Cloud sync (Supabase)',
        subtitle: 'Not configured. Data is stored only in this browser.',
        child: Text(
          'Build with --dart-define-from-file=supabase.json to enable sign-in and sync. See README.',
          style: context.text.bodySmall,
        ),
      );
    }
    if (Cloud.signedIn) {
      return Panel(
        title: 'Cloud sync (Supabase)',
        subtitle: 'Signed in as ${Cloud.user!.email}',
        trailing: store.syncing
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Pill(store.syncError == null ? 'Synced' : 'Sync error',
                icon: store.syncError == null ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                color: store.syncError == null ? AppColors.emerald : AppColors.rose),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (store.syncError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(store.syncError!, style: context.text.bodySmall?.copyWith(color: context.surfaces.negative)),
            ),
          if (store.lastSynced != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('Last synced ${DateFormat('d MMM, HH:mm').format(store.lastSynced!)} · '
                  '${store.records.length} calls, ${store.goals.length} goals', style: context.text.bodySmall),
            ),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(
              onPressed: store.syncing ? null : store.syncWithCloud,
              icon: const Icon(Icons.sync, size: 18),
              label: const Text('Sync now'),
            ),
            OutlinedButton.icon(
              onPressed: () => _run(Cloud.signOut),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Sign out'),
            ),
          ]),
        ]),
      );
    }
    return Panel(
      title: 'Cloud sync (Supabase)',
      subtitle: 'Sign in to back up and sync your calls across devices. Your current data is uploaded on first sign-in.',
      child: AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password (min 6 characters)'),
            onSubmitted: (_) => _run(() => Cloud.signIn(email.text.trim(), password.text)),
          ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(message!, style: context.text.bodySmall?.copyWith(color: AppColors.amber)),
            ),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton(
              onPressed: busy ? null : () => _run(() => Cloud.signIn(email.text.trim(), password.text)),
              child: const Text('Sign in'),
            ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => _run(() async {
                        final needsConfirm = await Cloud.signUp(email.text.trim(), password.text);
                        if (needsConfirm) message = 'Check your email to confirm your account, then sign in.';
                      }),
              child: const Text('Create account'),
            ),
          ]),
        ]),
      ),
    );
  }
}
