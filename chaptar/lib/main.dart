import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'cloud.dart';
import 'screens/auth_screens.dart';
import 'screens/home_shell.dart';
import 'state/auth_state.dart';
import 'state/library_state.dart';
import 'state/reader_settings.dart';
import 'state/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init(); // opens SQLite
  await Cloud.init(); // connects Firebase (if configured)
  final auth = AuthState();
  await auth.restore();
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProxyProvider<AuthState, LibraryState>(
        lazy: false,
        create: (_) => LibraryState(),
        update: (_, a, lib) {
          lib!.setUser(a.signedIn ? a.id : null);
          return lib;
        },
      ),
      ChangeNotifierProvider(create: (_) => ReaderSettings()),
    ],
    child: const ChaptarApp(),
  ));
}

class ChaptarApp extends StatelessWidget {
  const ChaptarApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData build(Brightness b) {
      final base = ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2F6F62), brightness: b),
      );
      return base.copyWith(
        textTheme: GoogleFonts.figtreeTextTheme(base.textTheme),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10)))),
      );
    }

    return MaterialApp(
      title: 'Chaptar',
      debugShowCheckedModeBanner: false,
      theme: build(Brightness.light),
      darkTheme: build(Brightness.dark),
      home: Consumer<AuthState>(
        builder: (_, auth, __) => auth.signedIn ? const HomeShell() : const AuthGate(),
      ),
    );
  }
}
