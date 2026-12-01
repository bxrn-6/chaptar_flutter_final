import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../cloud.dart';
import '../state/auth_state.dart';
import '../state/library_state.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final lib = context.watch<LibraryState>();
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text(auth.name, style: Theme.of(context).textTheme.headlineSmall),
      Text('${auth.email} · ${auth.roleLabel}'),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          title: const Text('Reading stats'),
          subtitle: Text('${lib.offline.length} downloaded · ${lib.marks.length} bookmarks · ${lib.progress.length} books started'),
        ),
      ),
      Card(
        child: ListTile(
          leading: Icon(Cloud.enabled ? Icons.cloud_done_outlined : Icons.cloud_off_outlined),
          title: Text(Cloud.enabled ? 'Cloud sync: Firebase' : 'Cloud sync not set up'),
          subtitle: Text(lib.lastSync),
          trailing: Cloud.enabled ? TextButton(onPressed: lib.syncNow, child: const Text('Sync now')) : null,
        ),
      ),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: OutlinedButton(onPressed: auth.signOut, child: const Text('Log out'))),
    ]);
  }
}
