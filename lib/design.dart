import 'package:flutter/material.dart';
import 'data.dart';
import 'extra.dart';
export 'dashboard_screen.dart';
import 'main.dart';
export 'transactions_screen.dart';
import 'more.dart';

const deep = Color(0xFF0F5C45);
TextStyle bold(double s, [Color? c]) => TextStyle(fontSize: s, fontWeight: FontWeight.w700, color: c);
const small = TextStyle(fontSize: 11, color: Colors.grey);
Map accOf(Map t) => store.acc.firstWhere((a) => a['id'] == t['acc'], orElse: () => {'bank': '?', 'number': ''});
String last4(String n) => n.length > 4 ? n.substring(n.length - 4) : n;
Widget logo(String bank) => CircleAvatar(backgroundColor: deep.withOpacity(.12),
    child: Text(bank.split(' ').where((w) => w.length > 2).take(3).map((w) => w[0]).join(), style: bold(12, green)));

const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
String day(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
String short(String b) => const {'Commercial Bank of Ethiopia': 'CBE', 'Bank of Abyssinia': 'BoA', 'Awash Bank': 'Awash'}[b] ?? b;

Widget txRow(BuildContext c, Map t) {
  final a = accOf(t), up = t['amt'] > 0, at = DateTime.parse(t['date']);
  final named = !['Payment', 'Money received'].contains(t['who']);
  return ListTile(leading: logo(a['bank']), onTap: () => details(c, t),
    title: Text('${short(a['bank'])} • ${t['who']}', style: bold(14)),
    subtitle: Text('${named && up ? 'Received' : t['cat']} • Account ****${last4(a['number'])}', style: small),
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

