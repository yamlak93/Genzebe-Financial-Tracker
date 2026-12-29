import 'package:flutter/material.dart';
import 'design.dart';
import 'extra.dart';
import 'main.dart';
import 'more.dart';

List<Widget> home(BuildContext c, VoidCallback sync, ValueChanged<int> go) {
  final inc = store.income(), exp = store.expense();
  final limit = store.budget.values.fold(0.0, (double s, v) => s + v);
  final used = inc > 0 ? (exp / inc).clamp(0.0, 1.0).toDouble() : 0.0;
  final recent = store.tx.toList()..sort((a, b) => b['date'].compareTo(a['date']));
  Widget action(IconData i, String l, VoidCallback f) => Expanded(child: Card(child: InkWell(onTap: f,
      child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [Icon(i), Text(l)])))));
  return [
    Row(children: [
      IconButton.filled(style: IconButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white), icon: const Icon(Icons.grid_view_rounded), onPressed: () => go(4)),
      const SizedBox(width: 24),
      Expanded(child: InkWell(onTap: () => go(1), child: const InputDecorator(decoration: InputDecoration(filled: false, prefixIcon: Icon(Icons.search)), child: Text('Search...', style: small)))),
      const SizedBox(width: 12),
      CircleAvatar(backgroundColor: Colors.white, child: Text((store.d['name'] ?? 'G').toString().characters.first.toUpperCase(), style: bold(16, deep))),
    ]),
    const SizedBox(height: 14),
    Row(children: [const Text('Monthly Overview'), const Spacer(), IconButton(icon: Icon(store.d['hide'] ? Icons.visibility_off : Icons.visibility),
        onPressed: () { store.d['hide'] = !store.d['hide']; store.save(); })]),
    Text(money(store.total), style: bold(34, deep)),
    const SizedBox(height: 8),
    Row(mainAxisAlignment: MainAxisAlignment.end, children: [stat('Spent', exp), const SizedBox(width: 24), stat('Remaining', inc - exp)]),
    Container(margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Color(0x660F5C45)])),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [bubble(((1 - used) * 100).round(), deep), bubble((used * 100).round(), Colors.black), SizedBox(width: 70, height: 48, child: CustomPaint(painter: Dots()))])),
    Card(child: ListTile(onTap: () => go(2), title: Text('Monthly Budget Status', style: bold(14)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Spent ${money(exp)} of ${money(limit)} budget', style: small),
        LinearProgressIndicator(value: limit > 0 ? (exp / limit).clamp(0.0, 1.0).toDouble() : 0.0, color: exp > limit && limit > 0 ? red : deep),
        const SizedBox(height: 6),
        if (limit > 0) Text('${(exp / limit * 100).round()}% used • ${money(limit - exp)} remaining', style: small),
        Text('Income: +${money(inc)}   Expenses: -${money(exp)}   Net: ${money(inc - exp)}', style: small),
        if (inc > exp) Text('💡 On track • Saving ${((inc - exp) / inc * 100).round()}% of income', style: small),
      ]))),
    Row(children: [action(Icons.add, 'Add', () => addManual(c)), action(Icons.sms_outlined, 'SMS Sync', sync), action(Icons.notifications_outlined, 'Alerts', () => openNotifications(c))]),
    Padding(padding: const EdgeInsets.all(8), child: Text('Bank Accounts', style: bold(16))),
    if (store.acc.isEmpty) const Card(child: ListTile(title: Text('No accounts yet'), subtitle: Text('Tap SMS Sync or add one in Settings'))),
    for (final a in store.acc) Card(child: ListTile(leading: logo(a['bank']), title: Text(a['bank'], style: bold(13)),
        subtitle: Text('••${last4(a['number'])}${a['time'] == '' ? '' : ' • Updated ${day(DateTime.parse(a['time']))}'}', style: small), trailing: Text(money(a['bal']), style: bold(13)), onTap: () => editAccount(c, a))),
    Row(children: [Padding(padding: const EdgeInsets.all(8), child: Text('Recent Transactions', style: bold(16))), const Spacer(), TextButton(onPressed: () => go(1), child: const Text('View All'))]),
    for (final t in recent.take(5)) Card(child: txRow(c, t)),
  ];
}


class Dots extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    for (var x = 5.0; x < s.width; x += 9) {
      for (var y = 5.0; y < s.height; y += 9) { c.drawCircle(Offset(x, y), 2.2, Paint()..color = Colors.grey.withOpacity(1 - x / s.width)); }
    }
  }
  @override
  bool shouldRepaint(Dots old) => false;
}
