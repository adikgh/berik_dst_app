import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import 'home.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  final _passF = FocusNode();
  bool _hide = true;
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _phone.dispose();
    _pass.dispose();
    _passF.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final ph = phone10(_phone.text);
    if (ph.length < 10 || _pass.text.isEmpty) {
      setState(() => _err = errText('wrong'));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.i.login(ph, _pass.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } catch (e) {
      setState(() => _err = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/icon.png', width: 72, height: 72),
                  const SizedBox(height: 12),
                  const Text.rich(
                    TextSpan(children: [
                      TextSpan(text: 'BERIK '),
                      TextSpan(text: 'POS', style: TextStyle(color: kGreen)),
                    ]),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [PhoneMask()],
                    // iPhone-ның сан пернетақтасында «Келесі» жоқ: нөмір толғанда құпиясөзге өзі өтеді
                    onChanged: (v) {
                      if (phone10(v).length == 10 && _pass.text.isEmpty) _passF.requestFocus();
                    },
                    decoration: const InputDecoration(prefixIcon: Ico(Far.phoneAlt, size: 17, color: kMuted), hintText: '8 (700) 000-00-00'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    focusNode: _passF,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.go,
                    obscureText: _hide,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      prefixIcon: const Ico(Far.lock, size: 17, color: kMuted),
                      hintText: tw('Құпиясөз', 'Пароль', 'Password', 'Parol', 'Сырсөз'),
                      suffixIcon: IconButton(
                        icon: Ico(_hide ? Far.eyeSlash : Far.eye),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                  ),
                  if (_err != null) ...[
                    const SizedBox(height: 12),
                    Text(_err!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _login,
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        : Text(tw('Кіру', 'Вход', 'Log in', 'Kirish', 'Кирүү'), style: const TextStyle(fontSize: 16)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (l, n) in langs)
                        TextButton(
                          onPressed: () async {
                            await Api.i.setLang(l);
                            setState(() {});
                          },
                          style: TextButton.styleFrom(minimumSize: const Size(52, 44), padding: const EdgeInsets.symmetric(horizontal: 6)),
                          child: Text(n,
                              style: TextStyle(fontWeight: Api.i.lang == l ? FontWeight.w600 : FontWeight.w400)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
