import 'package:appwrite/appwrite.dart';
import 'package:flutter/material.dart';
import 'appwrite_config.dart';
import 'main.dart';
import 'rydgo_function_service.dart';

enum _AuthChannel { phone, email }

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  _AuthChannel _channel = _AuthChannel.phone;
  bool _register = false;
  bool _otpSent = false;
  bool _busy = false;
  String? _tokenId;
  String? _tokenUserId;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  String get _identifier => _channel == _AuthChannel.phone
      ? '+91${_phone.text.trim().replaceAll(RegExp(r'[^0-9]'), '')}'
      : _email.text.trim().toLowerCase();

  Future<void> _sendOtp() async {
    if (_register && _name.text.trim().isEmpty) {
      setState(() => _error = 'Enter your full name.');
      return;
    }
    if (_channel == _AuthChannel.phone &&
        !RegExp(r'^\+91[6-9][0-9]{9}$').hasMatch(_identifier)) {
      setState(() => _error = 'Enter a valid 10-digit Indian mobile number.');
      return;
    }
    if (_channel == _AuthChannel.email &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_identifier)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      final userId = ID.unique();
      final token = _channel == _AuthChannel.phone
          ? await RydgoBackend.account.createPhoneToken(
              userId: userId, phone: _identifier)
          : await RydgoBackend.account.createEmailToken(
              userId: userId, email: _identifier);
      if (!mounted) return;
      setState(() {
        _tokenId = token.$id;
        _tokenUserId = token.userId;
        _otpSent = true;
        _notice = _channel == _AuthChannel.phone
            ? 'Enter the verification code sent by SMS to $_identifier.'
            : 'Enter the verification code sent to $_identifier.';
      });
    } on AppwriteException catch (err) {
      if (mounted) {
        final message = err.message ?? 'Could not send OTP.';
        final phoneLimitReached = _channel == _AuthChannel.phone &&
            RegExp(r'(limit|quota).*(exceed|reached)|(exceed|reached).*(limit|quota)',
              caseSensitive: false).hasMatch(message);
        setState(() => _error = phoneLimitReached
            ? 'Phone OTP limit reached for this billing cycle. Switch to Email OTP, or ask the project owner to review Appwrite phone authentication limits and SMS delivery settings.'
            : '$message Check Appwrite Auth settings and delivery provider.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send OTP. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otp.text.trim();
    if (_tokenId == null || !RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit OTP.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      // Reuse an existing authenticated session when it belongs to the
      // OTP user. Only replace a session belonging to a different account.
      bool sessionReady = false;
      try {
        final current = await RydgoBackend.account.get();
        if (current.$id == _tokenUserId) {
          sessionReady = true;
        } else {
          await RydgoBackend.account.deleteSession(sessionId: 'current');
        }
      } on AppwriteException catch (sessionError) {
        if (sessionError.code != 401) rethrow;
      }

      if (!sessionReady) {
        try {
          await RydgoBackend.account.createSession(
            userId: _tokenUserId!, secret: code);
        } on AppwriteException catch (createError) {
          // A session may have become active between the check and exchange.
          final message = (createError.message ?? '').toLowerCase();
          if (!message.contains('session is active') &&
              !message.contains('active session')) {
            rethrow;
          }
          final current = await RydgoBackend.account.get();
          if (current.$id != _tokenUserId) rethrow;
        }
      }
      if (_register && _name.text.trim().isNotEmpty) {
        await RydgoBackend.account.updateName(name: _name.text.trim());
      }
      await RydgoFunctionService.provisionProfile(
        fullName: _register ? _name.text.trim() : '',
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const RoleHomePage()),
      );
    } on AppwriteException catch (err) {
      if (mounted) setState(() => _error = err.message ?? 'OTP verification failed. Try again.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not verify OTP. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeChannel(_AuthChannel channel) {
    setState(() {
      _channel = channel;
      _otpSent = false;
      _tokenId = null;
      _tokenUserId = null;
      _otp.clear();
      _error = null;
      _notice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + keyboardInset),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.electric_moped, size: 64, color: Color(0xFF5B43D6)),
          const SizedBox(height: 12),
          const Text('RYDGO', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(_register ? 'Create your account' : 'Welcome to RYDGO',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          if (!_otpSent) ...[
            SegmentedButton<_AuthChannel>(
              segments: const [
                ButtonSegment(value: _AuthChannel.phone, label: Text('Phone OTP'), icon: Icon(Icons.sms_outlined)),
                ButtonSegment(value: _AuthChannel.email, label: Text('Email OTP'), icon: Icon(Icons.email_outlined)),
              ],
              selected: {_channel},
              onSelectionChanged: (v) => _changeChannel(v.first),
            ),
            const SizedBox(height: 16),
            if (_register) ...[
              TextField(controller: _name, keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words, autocorrect: false,
                decoration: const InputDecoration(labelText: 'Full name', border: OutlineInputBorder())),
              const SizedBox(height: 12),
            ],
            if (_channel == _AuthChannel.phone)
              TextField(controller: _phone, keyboardType: TextInputType.phone,
                maxLength: 10, autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 ',
                  border: OutlineInputBorder(), counterText: '')),
            if (_channel == _AuthChannel.email)
              TextField(
                key: const ValueKey('rydgo-email-input'),
                controller: _email,
                // Force the standard alphabet keyboard on Android devices where
                // the emailAddress input type is incorrectly opening a numeric layout.
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.none,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  hintText: 'name@example.com',
                  border: OutlineInputBorder(),
                ),
              ),
          ] else ...[
            Text(_notice ?? 'Enter the OTP sent to you.'),
            const SizedBox(height: 14),
            TextField(controller: _otp, keyboardType: TextInputType.number,
              maxLength: 6, autofillHints: const [AutofillHints.oneTimeCode],
              decoration: const InputDecoration(labelText: '6-digit OTP', border: OutlineInputBorder(), counterText: '')),
            TextButton(onPressed: _busy ? null : () => setState(() {
              _otpSent = false; _tokenId = null; _otp.clear(); _error = null;
            }), child: const Text('Change contact details')),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(
              color: _error!.toLowerCase().contains('phone otp limit')
                  ? Colors.deepOrange.shade800 : Colors.red,
            )),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _busy ? null : (_otpSent ? _verifyOtp : _sendOtp),
            child: Padding(padding: const EdgeInsets.all(13),
              child: _busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_otpSent ? 'Verify & continue' : 'Send OTP')),
          ),
          TextButton(
            onPressed: _busy ? null : () => setState(() {
              _register = !_register; _otpSent = false; _tokenId = null;
              _otp.clear(); _error = null; _notice = null;
            }),
            child: Text(_register ? 'Already registered? Sign in' : 'New to RYDGO? Create an account')),
          const SizedBox(height: 14),
          const Text('Secure sign-in with phone or email one-time password.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
      ),
        ),
      )),
    );
  }
}
