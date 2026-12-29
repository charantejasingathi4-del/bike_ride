import 'package:appwrite/appwrite.dart';
import 'package:flutter/material.dart';
import 'appwrite_config.dart';
import 'main.dart';
import 'rydgo_function_service.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose(); _email.dispose(); _password.dispose(); super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.length < 8 ||
        (_register && _name.text.trim().isEmpty)) {
      setState(() => _error = 'Enter all required fields. Password must be at least 8 characters.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      if (_register) {
        await RydgoBackend.account.create(
          userId: ID.unique(), email: _email.text.trim(),
          password: _password.text, name: _name.text.trim(),
        );
      }
      await RydgoBackend.account.createEmailPasswordSession(
        email: _email.text.trim(), password: _password.text,
      );
      // Create or verify the rider profile on the trusted backend after login.
      await RydgoFunctionService.provisionProfile(
        fullName: _register ? _name.text.trim() : '',
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const RoleHomePage()),
      );
    } on AppwriteException catch (err) {
      setState(() => _error = err.message ?? 'Authentication failed. Code: ' + (err.code?.toString() ?? 'unknown'));
    } catch (_) {
      setState(() => _error = 'Could not connect. Check your internet and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.electric_moped, size: 64, color: Color(0xFF5B43D6)),
          const SizedBox(height: 12),
          const Text('RYDGO', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(_register ? 'Create your account' : 'Welcome back',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 28),
          if (_register) ...[
            TextField(controller: _name, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name', border: OutlineInputBorder())),
            const SizedBox(height: 12),
          ],
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _password, obscureText: true,
            autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password (minimum 8 characters)', border: OutlineInputBorder())),
          if (_error != null) ...[
            const SizedBox(height: 12), Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 18),
          FilledButton(onPressed: _busy ? null : _submit,
            child: Padding(padding: const EdgeInsets.all(13),
              child: _busy ? const CircularProgressIndicator() : Text(_register ? 'Create account' : 'Sign in'))),
          TextButton(onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; }),
            child: Text(_register ? 'Already registered? Sign in' : 'New to RYDGO? Create an account')),
          const SizedBox(height: 16),
          const Text('Email/password authentication. Phone OTP is not enabled.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
      ),
    ))),
  );
}
