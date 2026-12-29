import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'extra.dart';
import 'main.dart';
import 'onboarding_screen.dart';
import 'ui.dart';

String hash(String p) => sha256.convert(utf8.encode(p)).toString();
void set(String k, dynamic v) { store.d[k] = v; store.save(); }
Future<bool> fingerprint() async {
  try {
    return await LocalAuthentication().authenticate(localizedReason: 'Unlock Genzebe', options: const AuthenticationOptions(biometricOnly: true));
  } catch (_) { return false; }
}

class Gate extends ConsumerStatefulWidget {
  const Gate({super.key});
  @override
  ConsumerState<Gate> createState() => _Gate();
}
class _Gate extends ConsumerState<Gate> {
  bool unlocked = false;
  @override
  Widget build(BuildContext c) {
    final d = ref.watch(provider).d;
    if (d['onboarded'] != true) { unlocked = true; return const Onboarding(); }
    if (d['pin'] == null) { unlocked = true; return const SignUp(); }
    return unlocked ? const Home() : Lock(() => setState(() => unlocked = true));
  }
}

class Lock extends StatefulWidget {
  final VoidCallback open;
  const Lock(this.open, {super.key});
  @override
  State<Lock> createState() => _Lock();
}
class _Lock extends State<Lock> {
  String pin = '';
  bool get bio => store.d['bio'] != false;
  @override
  void initState() { super.initState(); if (bio) finger(); }
  Future<void> finger() async { if (await fingerprint() && mounted) widget.open(); }
  void press(String k) {
    if (k == 'F') { if (bio) finger(); return; }
    setState(() {
      if (k == '<') { if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1); }
      else if (pin.length < 6) { pin += k; }
    });
    if (pin.length == 6) {
      if (hash(pin) == store.d['pin']) { widget.open(); } else { setState(() => pin = ''); }
    }
  }
  @override
  Widget build(BuildContext c) => Scaffold(body: backdrop(c, SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
    Center(child: pill('🔒 Local Protection')),
    const Icon(Icons.account_balance_wallet_outlined, size: 64, color: leaf),
    Text('Genzebe\nFinancial Tracker', textAlign: TextAlign.center, style: strong(28, leaf)),
    const Text('Welcome back • Offline-First Storage', textAlign: TextAlign.center, style: muted),
    if (bio) box(ListTile(onTap: finger, leading: const CircleAvatar(radius: 28, backgroundColor: Color(0xFFD5F5E3), child: Icon(Icons.fingerprint, size: 34, color: forest)),
        title: Text('Unlock with Fingerprint', style: strong(16)), subtitle: const Text('Touch the sensor or enter your 6-digit PIN below', style: muted))),
    const Padding(padding: EdgeInsets.all(10), child: Text('ENTER 6-DIGIT PIN', textAlign: TextAlign.center, style: muted)),
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < 6; i++) Container(width: 32, height: 32, margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: i < pin.length ? forest : Colors.grey)),
        child: Icon(i < pin.length ? Icons.circle : Icons.circle_outlined, size: 14, color: i < pin.length ? forest : Colors.grey))]),
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, childAspectRatio: 2, children: [
      for (final k in ['1','2','3','4','5','6','7','8','9','F','0','<']) Card(child: InkWell(onTap: () => press(k), child: Center(
          child: k == 'F' ? Icon(Icons.fingerprint, color: bio ? forest : Colors.grey) : k == '<' ? const Icon(Icons.backspace_outlined) : Text(k, style: strong(22))))),
    ]),
    TextButton(onPressed: () async {
      final r = await ask(c, 'Forgot PIN', {'Your birth town?': ''});
      if (r != null && hash(r[0].toLowerCase()) == store.d['answer']) set('pin', null);
    }, child: const Text('Forgot PIN?')),
    const Text('All data is stored on this device.', textAlign: TextAlign.center, style: muted),
  ]))));
}
