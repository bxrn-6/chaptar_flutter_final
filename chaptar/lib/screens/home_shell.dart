import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../state/auth_state.dart';
import '../state/library_state.dart';
import 'library_screen.dart';
import 'profile_screen.dart';
import 'studio_screen.dart';

/// Bottom navigation is built from the account role.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final tabs = <(String, IconData, Widget)>[
      if (auth.canRead) ('Library', Icons.local_library_outlined, const LibraryScreen()),
      if (auth.canRead) ('My shelf', Icons.download_done_outlined, const LibraryScreen(shelfOnly: true)),
      if (auth.canWrite) ('Author Studio', Icons.edit_note_outlined, const StudioScreen()),
      ('Profile', Icons.person_outline, const ProfileScreen()),
    ];
    if (_i >= tabs.length) _i = 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('Chaptar', style: GoogleFonts.literata(fontWeight: FontWeight.w600)),
        actions: const [_SyncChip()],
      ),
      body: IndexedStack(index: _i, children: [for (final t in tabs) t.$3]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.$2), label: t.$1)],
      ),
    );
  }
}

/// Real-time sync status via StreamBuilder; tap to simulate going offline/online.
class _SyncChip extends StatelessWidget {
  const _SyncChip();

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryState>();
    return StreamBuilder<String>(
      stream: lib.syncStream,
      initialData: lib.lastSync,
      builder: (_, snap) => TextButton.icon(
        onPressed: () {
          lib.toggleOnline();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(lib.online ? 'Back online' : 'Offline mode on')));
        },
        icon: Icon(lib.online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, size: 18),
        label: Text(snap.data ?? '', style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
