import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'data.dart';
import 'extra.dart';
import 'more.dart';
import 'main.dart';

String hash(String p) => sha256.convert(utf8.encode(p)).toString();
void set(String k, dynamic v) { store.d[k] = v; store.save(); }
Widget hero(List<Widget> c) => Container(padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [dark, green])),
    child: DefaultTextStyle(style: const TextStyle(color: Colors.white, fontSize: 15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: c)));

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
    if (!unlocked) return Lock(() => setState(() => unlocked = true));
    return const Home();
  }
}

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _Onboarding();
}
class _Onboarding extends State<Onboarding> {
  int step = 0;
  final banks = <String>{...senders.keys};
  Widget info(IconData i, String t, String s) => Card(child: ListTile(leading: Icon(i, color: green), title: Text(t), subtitle: Text(s)));
  void finish() => set('onboarded', true);
  Future<void> next() async {
    if (step == 1) {
      set('banks', banks.toList());
      set('auto', await Permission.sms.request().isGranted);
    }
    if (step == 2) return finish();
    setState(() => step++);
  }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(['Welcome', 'SMS Auto-Sync Setup', 'Protect Your Data'][step]),
        leading: step > 0 ? BackButton(onPressed: () => setState(() => step--)) : null,
        actions: [if (step == 0) TextButton(onPressed: finish, child: const Text('Skip'))]),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      if (step == 0) ...[
        const Icon(Icons.account_balance_wallet, size: 110, color: green),
        const Text('Track Every Birr\nAutomatically', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        info(Icons.sms_outlined, 'Automatic SMS Detection', 'Reads bank messages when the app opens or you sync.'),
        info(Icons.account_balance_outlined, 'Combined ETB Balance', 'All your accounts in one total.'),
        info(Icons.storage, 'Local Storage', 'Your data stays on your phone.'),
      ],
      if (step == 1) ...[
        hero(const [Text('Android SMS Permission\n\nBank messages are read on this device only and never uploaded.')]),
        const SizedBox(height: 16),
        Wrap(spacing: 8, children: [for (final b in senders.keys) FilterChip(label: Text(b), selected: banks.contains(b),
            onSelected: (v) => setState(() => v ? banks.add(b) : banks.remove(b)))]),
        TextButton(onPressed: () => setState(() => step++), child: const Text('Setup manually instead')),
      ],
      if (step == 2) ...[
        hero(const [Text('Your Data Stays on Your Device\nNo cloud account, no server.')]),
        info(Icons.payments_outlined, 'Default currency', 'ETB (Ethiopian Birr)'),
        info(Icons.lock_outline, 'PIN and fingerprint', 'Create your account on the next screen.'),
      ],
    ]),
    bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(16),
        child: FilledButton(onPressed: next, child: Text(['Get Started', 'Grant SMS Access & Continue', 'Finish & Open Dashboard'][step])))),
  );
}

class Lock extends StatefulWidget {
  final VoidCallback open;
  const Lock(this.open, {super.key});
  @override
  State<Lock> createState() => _Lock();
}
class _Lock extends State<Lock> {
  String pin = '';
  Future<void> finger() async {
    try {
      if (await LocalAuthentication().authenticate(localizedReason: 'Unlock Genzebe', options: const AuthenticationOptions(biometricOnly: true))) widget.open();
    } catch (_) {}
  }
  void press(String k) {
    if (k == 'F') { finger(); return; }
    setState(() {
      if (k == '<') { if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1); }
      else if (pin.length < 6) { pin += k; }
    });
    if (pin.length == 6) {
      if (hash(pin) == store.d['pin']) { widget.open(); } else { setState(() => pin = ''); }
    }
  }
  @override
  Widget build(BuildContext c) => Scaffold(body: SafeArea(child: Column(children: [
    const Spacer(),
    const Icon(Icons.shield_outlined, size: 64, color: green),
    const Text('Genzebe Financial Tracker', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    const SizedBox(height: 16),
    Text('●' * pin.length + '○' * (6 - pin.length), style: const TextStyle(fontSize: 30, color: green)),
    const Spacer(),
    for (final row in const [['1','2','3'], ['4','5','6'], ['7','8','9'], ['F','0','<']])
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final k in row)
        Padding(padding: const EdgeInsets.all(6), child: FilledButton.tonal(onPressed: () => press(k),
          style: FilledButton.styleFrom(minimumSize: const Size(90, 60)),
          child: k == 'F' ? const Icon(Icons.fingerprint) : k == '<' ? const Icon(Icons.backspace_outlined) : Text(k, style: const TextStyle(fontSize: 22))))]),
    TextButton(onPressed: () async {
      final r = await ask(c, 'Forgot PIN', {'Your birth town?': ''});
      if (r != null && hash(r[0].toLowerCase()) == store.d['answer']) set('pin', null);
    }, child: const Text('Forgot PIN?')),
  ])));
}

List<Widget> insights() {
  final now = DateTime.now(), spentNow = store.expense(), last = store.expense(1);
  final months = [for (var i = 5; i >= 0; i--) store.expense(i)];
  final max = months.fold(1.0, (a, b) => a > b ? a : b);
  final days = DateTime(now.year, now.month + 1, 0).day;
  final limit = store.budget.values.fold(0.0, (a, b) => a + b);
  final forecast = spentNow / now.day * days;
  return [
    hero([
      const Text('Monthly Comparison'),
      Text('This month: ${money(spentNow)}\nLast month: ${money(last)}'),
      const SizedBox(height: 12),
      SizedBox(height: 90, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final m in months)
        Expanded(child: Container(height: 4 + 86 * m / max, margin: const EdgeInsets.symmetric(horizontal: 4), color: Colors.white70))])),
      const Text('Last 6 months'),
    ]),
    Card(child: ListTile(leading: const Icon(Icons.trending_up), title: const Text('Spending forecast'),
        subtitle: Text('${money(spentNow / now.day)} per day, about ${money(forecast)} by month end.'
            '${limit > 0 ? '\nSafe daily spend: ${money((limit - spentNow).clamp(0, limit) / (days - now.day + 1))}' : ''}'))),
  ];
}

List<Widget> settings(BuildContext c, List<Widget> banks, List<Widget> reminders) {
  void page(String t, List<Widget> Function() body) => Navigator.push(c, MaterialPageRoute(builder: (_) => Consumer(builder: (_, ref, __) {
    ref.watch(provider);
    return Scaffold(appBar: AppBar(title: Text(t)), body: ListView(padding: const EdgeInsets.all(16), children: body()));
  })));
  Widget item(IconData i, String t, VoidCallback f) => Card(child: ListTile(leading: Icon(i, color: green), title: Text(t), trailing: const Icon(Icons.chevron_right), onTap: f));
  Widget toggle(String t, bool v, ValueChanged<bool> f) => SwitchListTile(title: Text(t), value: v, onChanged: f);
  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Copied. Paste it somewhere safe.')));
  }
  return [
    item(Icons.account_balance, 'Manage banks & accounts', () => page('Banks', () => banks)),
    item(Icons.alarm, 'Utility reminders', () => page('Reminders', () => reminders)),
    toggle('Read SMS automatically', store.d['auto'] == true, (v) => set('auto', v)),
    item(Icons.sms_failed_outlined, 'Unread bank messages (${(store.d['review'] ?? []).length})', () => page('To review', () => [
      for (final m in store.d['review'] ?? []) Card(child: ListTile(title: Text(m['from']), subtitle: Text(m['body'])))])),
    toggle('Dark mode', store.d['dark'] == true, (v) => set('dark', v)),
    item(Icons.backup_outlined, 'Back up (copy)', () => copy(jsonEncode(store.d))),
    item(Icons.restore, 'Restore from backup', () async {
      final r = await ask(c, 'Paste backup', {'Backup text': ''});
      if (r == null) return;
      try {
        final m = jsonDecode(r[0]) as Map<String, dynamic>;
        if (m['acc'] is List && m['tx'] is List) { store.d = {...store.d, ...m}; store.save(); }
      } catch (_) {}
    }),
    item(Icons.description_outlined, 'Export CSV (copy)', () => copy(['date,payee,category,amount',
        for (final t in store.tx) '${t['date']},"${'${t['who']}'.replaceAll('"', '""')}",${t['cat']},${t['amt']}'].join('\n'))),
    item(Icons.picture_as_pdf, 'Export PDF report (${store.label})', exportPdf),
    item(Icons.delete_forever, 'Clear data & reset', () async {
      if (await pick(c, 'Erase everything?', ['Erase', 'Cancel'], (s) => s) != 'Erase') return;
      await store.notes.cancelAll();
      store.d = {'acc': [], 'tx': [], 'budget': {}, 'rem': [], 'dark': false, 'hide': false};
      store.save();
    }),
  ];
}
