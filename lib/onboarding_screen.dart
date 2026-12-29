import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'data.dart';
import 'lock_screen.dart';
import 'main.dart';
import 'ui.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _Onboarding();
}
class _Onboarding extends State<Onboarding> {
  int step = 0;
  final banks = <String>{'Commercial Bank of Ethiopia', 'Awash Bank', 'Bank of Abyssinia', 'Telebirr'};
  Widget feature(IconData i, String t, String s) => box(ListTile(leading: CircleAvatar(backgroundColor: const Color(0xFFDCF3E6), child: Icon(i, color: forest)),
      title: Text(t, style: strong(15)), subtitle: Text(s, style: muted)));
  Widget toggle(String t, String s, bool v, ValueChanged<bool> f) => box(SwitchListTile(activeTrackColor: leaf, title: Text(t, style: strong(14)),
      subtitle: Text(s, style: muted), value: v, onChanged: (x) => setState(() => f(x))));
  Future<void> next() async {
    if (step == 1) {
      set('banks', banks.toList());
      set('auto', await Permission.sms.request().isGranted);
    }
    if (step == 2) return set('onboarded', true);
    setState(() => step++);
  }
  @override
  Widget build(BuildContext c) => Scaffold(body: backdrop(c, SafeArea(child: Column(children: [
    Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
      if (step == 0) ...[
        Row(children: [const Spacer(), pill('✅ Offline-First • No Backend'), const Spacer(), TextButton(onPressed: () => set('onboarded', true), child: const Text('Skip'))]),
        const SizedBox(height: 20),
        const Center(child: CircleAvatar(radius: 90, backgroundColor: Color(0x5586EFAC), child: CircleAvatar(radius: 72, backgroundColor: Color(0xFFB7F0D0),
            child: Icon(Icons.account_balance_wallet, size: 76, color: forest)))),
        const SizedBox(height: 24),
        Text('Track Every Birr\nAutomatically', textAlign: TextAlign.center, style: strong(28, leaf)),
        const Padding(padding: EdgeInsets.all(12), child: Text('Monitor CBE, Awash, Bank of Abyssinia, Dashen and more from bank SMS on your device.', textAlign: TextAlign.center)),
        feature(Icons.sms_outlined, 'Automatic SMS Detection', 'Reads bank messages when you open the app.'),
        feature(Icons.savings_outlined, 'Combined ETB Balance', 'Your total money across all accounts.'),
        feature(Icons.storage, '100% Local Storage', 'Your financial data stays on your device.'),
      ] else ...[
        Row(children: [IconButton.filledTonal(onPressed: () => setState(() => step--), icon: const Icon(Icons.arrow_back)),
            const SizedBox(width: 10), Text(step == 1 ? 'SMS Auto-Sync Setup' : 'Protect Your Data', style: strong(19))]),
        pill('Step ${step + 1} of 3'),
      ],
      if (step == 1) ...[
        banner([Text('Android SMS Permission', style: strong(18, Colors.white)), const SizedBox(height: 8),
            const Text('Bank SMS are read only on this device and never uploaded.')]),
        section('Select your banks to monitor'),
        Wrap(spacing: 8, children: [for (final b in senders.keys) FilterChip(label: Text(b), selected: banks.contains(b), selectedColor: const Color(0xFFBBF7D0),
            onSelected: (v) => setState(() => v ? banks.add(b) : banks.remove(b)))]),
        TextButton(onPressed: () => setState(() => step++), child: const Text('Setup Manually Instead')),
      ],
      if (step == 2) ...[
        banner([const Text('Offline-First Onboarding'), Text('Your Data Stays on Your Device', style: strong(20, Colors.white)), const Text('No cloud account, no server, no external sharing')]),
        section('Default currency'),
        feature(Icons.payments_outlined, 'ETB (Ethiopian Birr)', 'Primary currency for accounts and reports'),
        section('Security & access'),
        toggle('Fingerprint Biometrics', 'Quick unlock with your sensor', store.d['bio'] != false, (v) => set('bio', v)),
        toggle('Hide Balances', 'Mask totals until you tap the eye', store.d['hide'] == true, (v) => set('hide', v)),
        feature(Icons.lock_outline, '6-Digit App PIN Lock', 'You create it on the next screen'),
      ],
    ])),
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < 3; i++) Padding(padding: const EdgeInsets.all(4), child: CircleAvatar(radius: 4, backgroundColor: i == step ? leaf : Colors.grey.shade400))]),
    Padding(padding: const EdgeInsets.all(20), child: bigButton(['Get Started', 'Grant SMS Access & Continue', 'Finish & Open Dashboard'][step], next)),
  ]))));
}
