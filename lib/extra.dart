import 'dart:math';
import 'package:flutter/material.dart';
import 'data.dart';
import 'more.dart';
import 'main.dart';
import 'screens.dart';

class SignUp extends StatefulWidget {
  const SignUp({super.key});
  @override
  State<SignUp> createState() => _SignUp();
}
class _SignUp extends State<SignUp> {
  final f = List.generate(4, (_) => TextEditingController());
  String error = '';
  void submit() {
    final v = [for (final x in f) x.text.trim()];
    if (v[0].isEmpty || v[3].isEmpty || !RegExp(r'^\d{6}$').hasMatch(v[1]) || v[1] != v[2]) {
      setState(() => error = 'Fill every field. PINs must match and have 6 digits.');
      return;
    }
    store.d['name'] = v[0];
    store.d['answer'] = hash(v[3].toLowerCase());
    set('pin', hash(v[1]));
  }
  @override
  Widget build(BuildContext c) => Scaffold(appBar: AppBar(title: const Text('Create your account')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.lock_person, size: 72, color: green),
      for (var i = 0; i < 4; i++) TextField(controller: f[i], obscureText: i == 1 || i == 2,
          keyboardType: i == 1 || i == 2 ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: ['Your name', '6-digit PIN', 'Repeat PIN', 'Recovery: your birth town?'][i])),
      Text(error, style: const TextStyle(color: red)),
      FilledButton(onPressed: submit, child: const Text('Create account')),
    ]));
}

Future<void> addManual(BuildContext c) async {
  if (store.acc.isEmpty) return editAccount(c);
  final type = await pick(c, 'Type', ['Expense', 'Income'], (s) => s);
  if (type == null || !c.mounted) return;
  final r = await ask(c, type, {'Description': '', 'Amount (ETB)': ''});
  if (r == null || num_(r[1]) <= 0 || !c.mounted) return;
  final a = await pick(c, 'Account', store.acc, (a) => accName(a));
  if (a == null || !c.mounted) return;
  final cat = await pick(c, 'Category', cats, (s) => s);
  store.addTx(a, num_(r[1]) * (type == 'Income' ? 1 : -1), r[0], DateTime.now(), cat: cat ?? 'Other');
  store.save();
}

class Activity extends StatefulWidget {
  const Activity({super.key});
  @override
  State<Activity> createState() => _Activity();
}
class _Activity extends State<Activity> {
  String q = '', filter = 'All';
  @override
  Widget build(BuildContext c) {
    final list = store.ranged.where((t) => '${t['who']} ${t['cat']} ${t['amt']}'.toLowerCase().contains(q) &&
        (filter == 'All' || (filter == 'Income') == (t['amt'] > 0))).toList()..sort((a, b) => b['date'].compareTo(a['date']));
    return Column(children: [
      period(c),
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search transactions'), onChanged: (v) => setState(() => q = v.toLowerCase())),
      Wrap(spacing: 8, children: [for (final x in ['All', 'Income', 'Expenses']) ChoiceChip(label: Text(x), selected: filter == x, onSelected: (_) => setState(() => filter = x))]),
      TextButton.icon(onPressed: () => addManual(c), icon: const Icon(Icons.add), label: const Text('Add transaction')),
      if (list.isEmpty) const Text('No transactions'),
      for (final t in list) txTile(c, t),
    ]);
  }
}

class Donut extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final total = cats.fold(0.0, (double a, k) => a + store.rangeSpent(k));
    if (total <= 0) return;
    var start = -pi / 2;
    for (var i = 0; i < cats.length; i++) {
      final sweep = store.rangeSpent(cats[i]) / total * 2 * pi;
      c.drawArc(Offset.zero & s, start, sweep, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 24..color = colors[i]);
      start += sweep;
    }
  }
  @override
  bool shouldRepaint(Donut old) => true;
}
const colors = [dark, green, Colors.orange, Colors.blue, Colors.grey];

/// Score out of 100: up to 60 for saving 30% of income, 40 for staying within budgets.
int health() {
  final inc = store.income(), exp = store.expense();
  final saving = inc > 0 ? ((inc - exp) / inc / 0.3).clamp(0.0, 1.0) : 0.0;
  final set_ = cats.where((k) => (store.budget[k] ?? 0) > 0).toList();
  final ok = set_.isEmpty ? 0.0 : set_.where((k) => store.spent(k) <= store.budget[k]).length / set_.length;
  return (saving * 60 + ok * 40).round();
}

/// Payees paid in both this month and last month.
Set<String> recurring() {
  Set<String> names(int b) => {for (final t in store.month(b)) if (t['amt'] < 0 && t['who'] != 'Payment') t['who']};
  return names(0).intersection(names(1));
}

List<Widget> extras(BuildContext c) {
  final goals = store.d['goals'] ??= [];
  return [
    period(c),
    for (final k in cats) ListTile(dense: true, title: Text(k), trailing: Text(money(store.rangeSpent(k)))),
    Card(child: ListTile(leading: CircleAvatar(child: Text('${health()}')), title: const Text('Money health score'),
        subtitle: const Text('Based on your savings rate and budgets this month'))),
    Padding(padding: const EdgeInsets.all(24), child: Center(child: SizedBox(width: 140, height: 140, child: CustomPaint(painter: Donut())))),
    Wrap(spacing: 8, children: [for (var i = 0; i < cats.length; i++) Chip(avatar: CircleAvatar(backgroundColor: colors[i]), label: Text(cats[i]))]),
    if (recurring().isNotEmpty) Card(child: ListTile(title: const Text('Recurring payments'), subtitle: Text(recurring().join(', ')))),
    for (final g in goals) ListTile(title: Text('${g['name']}: ${money(g['saved'])} of ${money(g['target'])}'),
      subtitle: LinearProgressIndicator(value: g['target'] > 0 ? (g['saved'] / g['target']).clamp(0.0, 1.0).toDouble() : 0.0),
      onTap: () async {
        final r = await ask(c, g['name'], {'Saved so far': '${g['saved']}'});
        if (r != null) { g['saved'] = num_(r[0]); store.save(); }
      },
      onLongPress: () { goals.remove(g); store.save(); }),
    OutlinedButton(onPressed: () async {
      final r = await ask(c, 'Savings goal', {'Name': '', 'Target (ETB)': ''});
      if (r != null && num_(r[1]) > 0) { goals.add({'name': r[0], 'target': num_(r[1]), 'saved': 0.0}); store.save(); }
    }, child: const Text('Add savings goal')),
  ];
}
