import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../cloud.dart';
import '../models.dart';
import '../state/auth_state.dart';

/// Switches between the Login and Register screens.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _register = false;

  @override
  Widget build(BuildContext context) => _register
      ? RegisterScreen(onSwitch: () => setState(() => _register = false))
      : LoginScreen(onSwitch: () => setState(() => _register = true));
}

class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  const AuthLayout({super.key, required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Chaptar', style: GoogleFonts.literata(fontSize: 34, fontWeight: FontWeight.w600)),
                const SizedBox(height: 20),
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(color: cs.onSurfaceVariant)),
                if (!Cloud.enabled)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: const Text('Cloud sync is not set up yet. Accounts are stored on this device only.', style: TextStyle(fontSize: 13)),
                  ),
                const SizedBox(height: 16),
                ...children,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String? message;
  const _ErrorText(this.message);
  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox(height: 8)
      : Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error)));
}

// ------------------------------ LOGIN ------------------------------
class LoginScreen extends StatefulWidget {
  final VoidCallback onSwitch;
  const LoginScreen({super.key, required this.onSwitch});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<AuthState>().login(_email.text, _pass.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Log in to continue reading and writing.',
      children: [
        Form(
          key: _form,
          child: Column(children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) => v != null && RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim()) ? null : 'Enter a valid email address.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              decoration: InputDecoration(
                labelText: 'Password',
                suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _hide = !_hide)),
              ),
              validator: (v) => (v ?? '').isEmpty ? 'Enter your password.' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ]),
        ),
        _ErrorText(_error),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Log in'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(child: TextButton(onPressed: widget.onSwitch, child: const Text("Don't have an account? Register"))),
      ],
    );
  }
}

// ----------------------------- REGISTER -----------------------------
class RegisterScreen extends StatefulWidget {
  final VoidCallback onSwitch;
  const RegisterScreen({super.key, required this.onSwitch});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  Role _role = Role.reader;
  bool _hide = true;
  bool _busy = false;
  String? _error;

  static const _roles = {
    Role.reader: ('Reader', 'Browse the library and download stories to read offline.'),
    Role.writer: ('Writer', 'Draft, manage and publish manuscripts in the Author Studio.'),
    Role.both: ('Reader & Writer', 'Full access to the library and the Author Studio.'),
  };

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<AuthState>().register(_name.text, _email.text, _pass.text, _role);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AuthLayout(
      title: 'Create your account',
      subtitle: 'Choose how you want to use Chaptar.',
      children: [
        Form(
          key: _form,
          child: Column(children: [
            TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Full name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name.' : null),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) => v != null && RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim()) ? null : 'Enter a valid email address.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              decoration: InputDecoration(
                labelText: 'Password',
                suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _hide = !_hide)),
              ),
              validator: (v) => (v ?? '').length < 6 ? 'Use at least 6 characters.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              obscureText: _hide,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              validator: (v) => v != _pass.text ? 'Passwords do not match.' : null,
            ),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('I want to join as'),
        const SizedBox(height: 8),
        for (final e in _roles.entries)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: _role == e.key ? cs.primary : cs.outlineVariant, width: _role == e.key ? 2 : 1),
            ),
            child: ListTile(
              title: Text(e.value.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(e.value.$2),
              onTap: () => setState(() => _role = e.key),
            ),
          ),
        _ErrorText(_error),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Create account'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(child: TextButton(onPressed: widget.onSwitch, child: const Text('Already have an account? Log in'))),
      ],
    );
  }
}
