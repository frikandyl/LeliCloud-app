import 'dart:io';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import 'splash_screen.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/brand.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _server = TextEditingController(text: Settings.server);
  final _user = TextEditingController(text: Settings.username);
  final _pass = TextEditingController();
  final _code = TextEditingController();
  String? _mfaToken;
  bool _recovery = false;
  bool _busy = false;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var server = _server.text.trim();
      if (!server.startsWith('http')) server = 'https://$server';
      final api = Api(server);
      if (_mfaToken == null && !await api.isLeliCloud()) {
        throw ApiException(0, 'Op dit adres staat geen LeliCloud-server. Controleer het serveradres.');
      }
      final device = '${Platform.isIOS ? 'iPhone' : 'Android'} – LeliCloud-app';
      final r = _mfaToken == null
          ? await api.login(_user.text.trim(), _pass.text, device)
          : await api.mfa(_mfaToken!, _code.text.trim());
      if (r['mfa'] == 'code') {
        setState(() => _mfaToken = r['mfa_token'] as String);
        return;
      }
      await Settings.setServer(api.baseUrl);
      await Settings.setUsername(_user.text.trim());
      await Settings.setToken(r['token'] as String);
      if (!mounted) return;
      final name = ((r['user'] as Map?)?['display_name'] as String?) ?? _user.text.trim();
      // "Welkom terug, <naam>" en dan door naar de app
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => SplashScreen(login: true, name: name, next: (_) => const Root())), (_) => false);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
      if (e.message.contains('opnieuw in')) setState(() => _mfaToken = null);
    } catch (e) {
      setState(() => _error = 'Er ging iets mis: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mfa = _mfaToken != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Brand(size: 34, subtitle: "> jouw foto's, jouw server_"),
                  const SizedBox(height: 36),
                  Text(mfa ? 'Tweestapsverificatie' : 'Inloggen', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  if (!mfa) ...[
                    TextField(
                      controller: _server,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Serveradres', hintText: 'https://cloud.lelibyte.nl'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _user,
                      autocorrect: false,
                      textCapitalization: TextCapitalization.none,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(labelText: 'Gebruikersnaam'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _login(),
                      decoration: const InputDecoration(labelText: 'Wachtwoord'),
                    ),
                  ] else ...[
                    Text(_recovery
                        ? 'Vul een van je herstelcodes in (bijv. a1b2c-3d4e5). Elke code werkt één keer.'
                        : 'Open je authenticator-app en vul de code van 6 cijfers in.'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      autofocus: true,
                      keyboardType: _recovery ? TextInputType.text : TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 24, letterSpacing: 6, fontFamily: 'monospace'),
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(labelText: _recovery ? 'Herstelcode' : 'Code'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _recovery = !_recovery),
                      child: Text(_recovery ? 'Code uit de app gebruiken' : 'Telefoon kwijt? Gebruik een herstelcode'),
                    ),
                  ],
                  if (_error != null)
                    Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: LC.danger))),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _login,
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        : Text(mfa ? 'Verder' : 'Inloggen'),
                  ),
                  if (mfa)
                    TextButton(onPressed: () => setState(() => _mfaToken = null), child: const Text('Terug')),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
