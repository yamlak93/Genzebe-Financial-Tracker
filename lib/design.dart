import 'package:flutter/material.dart';
import 'data.dart';
import 'extra.dart';
import 'main.dart';
import 'more.dart';

const deep = Color(0xFF0F5C45);
TextStyle bold(double s, [Color? c]) => TextStyle(fontSize: s, fontWeight: FontWeight.w700, color: c);
const small = TextStyle(fontSize: 11, color: Colors.grey);
Map accOf(Map t) => store.acc.firstWhere((a) => a['id'] == t['acc'], orElse: () => {'bank': '?', 'number': ''});
String last4(String n) => n.length > 4 ? n.substring(n.length - 4) : n;
Widget logo(String bank) => CircleAvatar(backgroundColor: deep.withOpacity(.12),
    child: Text(bank.split(' ').where((w) => w.length > 2).take(3).map((w) => w[0]).join(), style: bold(12, green)));

Widget txRow(BuildContext c, Map t) {
  final a = accOf(t), up = t['amt'] > 0, at = DateTime.parse(t['date']);
  final named = !['Payment', 'Money received'].contains(t['who']);
  return ListTile(leading: logo(a['bank']), onTap: () => details(c, t),
    title: Text(named ? '${up ? 'From' : 'To'} ${t['who']}' : t['who'], style: bold(14)),
    subtitle: Text('${a['bank']} ••${last4(a['number'])} · ${t['cat']}', style: small),
    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text('${up ? '+' : '-'}${money(t['amt'].abs())}', style: bold(13, up ? green : red)),
      Text(TimeOfDay.fromDateTime(at).format(c), style: small),
      if (t['bal'] != null) Text('Bal: ${money(t['bal'])}', style: small),
    ]));
}

void details(BuildContext c, Map t) => showModalBottomSheet(context: c, isScrollControlled: true, showDragHandle: true,
  builder: (s) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
    Text(money(t['amt'].abs()), style: bold(30, t['amt'] > 0 ? green : red)),
    Text(t['who'], style: bold(16)),
    const SizedBox(height: 12),
    if (t['msg'] != null) SelectableText(t['msg'], style: small),
    Wrap(spacing: 8, children: [
      for (final k in cats) ChoiceChip(label: Text(k), selected: t['cat'] == k, onSelected: (_) { t['cat'] = k; store.save(); Navigator.pop(s); }),
    ]),
    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      FilledButton(onPressed: () async {
        Navigator.pop(s);
        final r = await ask(c, 'Edit', {'Paid to / from': t['who'], 'Amount (ETB)': '${t['amt'].abs()}'});
        if (r == null || num_(r[1]) <= 0) return;
        final value = num_(r[1]) * (t['amt'] > 0 ? 1 : -1);
        // A balance stated by the bank stays as it is.
        if (t['bal'] == null) accOf(t)['bal'] = (accOf(t)['bal'] ?? 0) + value - t['amt'];
        t['who'] = r[0];
        t['amt'] = value;
        store.save();
      }, child: const Text('Edit')),
      TextButton(onPressed: () {
        if (t['bal'] == null) accOf(t)['bal'] = (accOf(t)['bal'] ?? 0) - t['amt'];
        (store.d['gone'] ??= []).add(t['id']);
        store.tx.remove(t);
        store.save();
        Navigator.pop(s);
      }, child: const Text('Delete', style: TextStyle(color: red))),
    ]),
  ]))));

Widget stat(String l, double v) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(l, style: small), Text(money(v), style: bold(13))]);
Widget bubble(int p, Color c) => CircleAvatar(radius: 24, backgroundColor: c, child: Text('$p%', style: bold(12, Colors.white)));

List<Widget> home(BuildContext c, VoidCallback sync, ValueChanged<int> go) {
  final inc = store.income(), exp = store.expense();
  final limit = store.budget.values.fold(0.0, (double s, v) => s + v);
  final used = inc > 0 ? (exp / inc).clamp(0.0, 1.0).toDouble() : 0.0;
  final recent = store.tx.toList()..sort((a, b) => b['date'].compareTo(a['date']));
  Widget action(IconData i, String l, VoidCallback f) => Expanded(child: Card(child: InkWell(onTap: f,
      child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [Icon(i), Text(l)])))));
  return [
    Row(children: [Text('Hello ${store.d['name'] ?? ''}'), const Spacer(), IconButton(
        icon: Icon(store.d['hide'] ? Icons.visibility_off : Icons.visibility),
        onPressed: () { store.d['hide'] = !store.d['hide']; store.save(); })]),
    Text(money(store.total), style: bold(34, green)),
    const SizedBox(height: 8),
    Row(mainAxisAlignment: MainAxisAlignment.end, children: [stat('Spent', exp), const SizedBox(width: 24), stat('Remaining', inc - exp)]),
    Container(margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Color(0x660F5C45)])),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [bubble(((1 - used) * 100).round(), deep), bubble((used * 100).round(), Colors.black)])),
    Card(child: ListTile(onTap: () => go(2), title: Text('Monthly Budget Status', style: bold(14)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Spent ${money(exp)} of ${money(limit)} budget', style: small),
        LinearProgressIndicator(value: limit > 0 ? (exp / limit).clamp(0.0, 1.0).toDouble() : 0.0, color: exp > limit && limit > 0 ? red : deep),
        const SizedBox(height: 6),
        Text('Income +${money(inc)}   Expenses -${money(exp)}', style: small),
      ]))),
    Row(children: [action(Icons.add, 'Add', () => addManual(c)), action(Icons.sms_outlined, 'SMS Sync', sync), action(Icons.notifications_outlined, 'Alerts', () => openNotifications(c))]),
    Padding(padding: const EdgeInsets.all(8), child: Text('Bank Accounts', style: bold(16))),
    if (store.acc.isEmpty) const Card(child: ListTile(title: Text('No accounts yet'), subtitle: Text('Tap SMS Sync or add one in Settings'))),
    for (final a in store.acc) Card(child: ListTile(leading: logo(a['bank']), title: Text(a['bank'], style: bold(13)),
        subtitle: Text('••${last4(a['number'])}', style: small), trailing: Text(money(a['bal']), style: bold(13)), onTap: () => editAccount(c, a))),
    Row(children: [Padding(padding: const EdgeInsets.all(8), child: Text('Recent Transactions', style: bold(16))), const Spacer(), TextButton(onPressed: () => go(1), child: const Text('View All'))]),
    for (final t in recent.take(5)) Card(child: txRow(c, t)),
  ];
}

class Transactions extends StatefulWidget {
  const Transactions({super.key});
  @override
  State<Transactions> createState() => _Transactions();
}
class _Transactions extends State<Transactions> {
  String q = '', f = 'All';
  @override
  Widget build(BuildContext c) {
    final list = store.ranged.where((t) {
      final bank = accOf(t)['bank'];
      return '${t['who']} ${t['amt']} $bank ${t['msg']}'.toLowerCase().contains(q) &&
          (f == 'All' || f == bank || (f == 'Income' && t['amt'] > 0) || (f == 'Expenses' && t['amt'] < 0));
    }).toList()..sort((a, b) => b['date'].compareTo(a['date']));
    final days = <String, List>{};
    for (final t in list) { (days[t['date'].substring(0, 10)] ??= []).add(t); }
    final now = DateTime.now().toString().substring(0, 10);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Chip(label: Text('SMS Auto-Sync • ${store.tx.length} Total Transactions')),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final x in <String>{'All', for (final a in store.acc) a['bank'], 'Expenses', 'Income'})
          Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(x), selected: f == x, onSelected: (_) => setState(() => f = x))),
      ])),
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search transactions, reference...'), onChanged: (v) => setState(() => q = v.toLowerCase())),
      period(c),
      if (list.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No transactions')),
      for (final day in days.entries) ...[
        Padding(padding: const EdgeInsets.all(8), child: Text(day.key == now ? 'Today • ${day.key}' : day.key, style: bold(13))),
        Card(child: Column(children: [for (final t in day.value) txRow(c, t)])),
      ],
    ]);
  }
}
