import 'package:flutter/material.dart';
import 'design.dart';
import 'main.dart';
import 'more.dart';
import 'ui.dart';

String _fmt(String k) => day(DateTime.parse(k));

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
      header(c, 'Transactions'),
      Chip(label: Text('SMS Auto-Sync • ${store.tx.length} Total Transactions')),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final x in <String>{'All', for (final a in store.acc) a['bank'], 'Expenses', 'Income'})
          Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(x), selected: f == x, onSelected: (_) => setState(() => f = x))),
      ])),
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search transactions, reference...'), onChanged: (v) => setState(() => q = v.toLowerCase())),
      period(c),
      if (list.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No transactions')),
      for (final day in days.entries) ...[
        Padding(padding: const EdgeInsets.all(8), child: Text('${day.key == now ? 'Today • ' : day.key == DateTime.now().subtract(const Duration(days: 1)).toString().substring(0, 10) ? 'Yesterday • ' : ''}${_fmt(day.key)}', style: bold(13))),
        Card(child: Column(children: [for (final t in day.value) txRow(c, t)])),
      ],
    ]);
  }
}
