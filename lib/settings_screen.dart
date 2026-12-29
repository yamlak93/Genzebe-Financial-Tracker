import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'lock_screen.dart';
import 'main.dart';
import 'more.dart';
import 'ui.dart';

List<Widget> settings(BuildContext c, List<Widget> banks, List<Widget> reminders) {
  void page(String t, List<Widget> Function() body) => Navigator.push(c, MaterialPageRoute(builder: (_) => Consumer(builder: (_, ref, __) {
    ref.watch(provider);
    return Scaffold(appBar: AppBar(title: Text(t)), body: ListView(padding: const EdgeInsets.all(16), children: body()));
  })));
  Widget item(IconData i, String t, VoidCallback f, [String? sub]) => box(ListTile(onTap: f, trailing: const Icon(Icons.chevron_right),
      leading: CircleAvatar(backgroundColor: const Color(0xFFE3F1EC), child: Icon(i, color: forest)), title: Text(t, style: strong(14)), subtitle: sub == null ? null : Text(sub, style: muted)));
  Widget toggle(String t, bool v, ValueChanged<bool> f) => box(SwitchListTile(activeTrackColor: leaf, title: Text(t, style: strong(14)), value: v, onChanged: f));
  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Copied. Paste it somewhere safe.')));
  }
  return [
    header(c, 'Settings'),
    pill('Offline-First • No Backend'),
    box(ListTile(leading: const CircleAvatar(child: Icon(Icons.person)), title: Text(store.d['name'] ?? 'Genzebe', style: strong(15)),
        subtitle: Text('Local Profile • ${store.acc.length} Accounts Connected', style: muted))),
    section('SMS & bank management'),
    item(Icons.account_balance, 'Manage banks & accounts', () => page('Banks', () => banks)),
    item(Icons.alarm, 'Utility reminders', () => page('Reminders', () => reminders)),
    toggle('Read SMS automatically', store.d['auto'] == true, (v) => set('auto', v)),
    item(Icons.sms_failed_outlined, 'Unread bank messages (${(store.d['review'] ?? []).length})', () => page('To review', () => [
      for (final m in store.d['review'] ?? []) Card(child: ListTile(title: Text(m['from']), subtitle: Text(m['body'])))])),
    section('Preferences & security'),
    toggle('Fingerprint unlock', store.d['bio'] != false, (v) async {
      if (!v || await fingerprint()) set('bio', v);
    }),
    item(Icons.password, 'Change PIN', () async {
      final r = await ask(c, 'Change PIN', {'Current number PIN': '', 'New number PIN (6 digits)': ''});
      if (r != null && hash(r[0]) == store.d['pin'] && RegExp(r'^\d{6}$').hasMatch(r[1])) set('pin', hash(r[1]));
    }),
    toggle('Dark mode', store.d['dark'] == true, (v) => set('dark', v)),
    section('Data & backup'),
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
