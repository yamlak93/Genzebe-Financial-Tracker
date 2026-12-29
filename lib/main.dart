import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'data.dart';
import 'extra.dart';
import 'more.dart';
import 'screens.dart';

final store = Store();
final provider = ChangeNotifierProvider((_) => store);
const green = Color(0xFF16A34A), dark = Color(0xFF14532D), red = Color(0xFFDC2626);
String money(num v) => store.d['hide'] ? '••••' : 'ETB ${v.toStringAsFixed(2)}';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.init();
  store.checkDue();
  runApp(const ProviderScope(child: App()));
}

class App extends ConsumerWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    ThemeData theme(Brightness b) => ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green, brightness: b),
        scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFF8FAFC) : null,
        cardTheme: CardTheme(elevation: 1, color: b == Brightness.light ? Colors.white : null, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        inputDecorationTheme: const InputDecorationTheme(filled: true));
    return MaterialApp(
        builder: (c, child) => NavigationBarTheme(data: const NavigationBarThemeData(labelTextStyle: WidgetStatePropertyAll(TextStyle(color: Colors.white, fontSize: 11))), child: child!),title: 'Genzebe Financial Tracker', debugShowCheckedModeBanner: false,
        theme: theme(Brightness.light), darkTheme: theme(Brightness.dark),
        themeMode: ref.watch(provider).d['dark'] ? ThemeMode.dark : ThemeMode.light, home: const Gate());
  }
}

/// Simple input dialog. Returns null when cancelled.
Future<List<String>?> ask(BuildContext c, String title, Map<String, String> fields) {
  final ctl = [for (final v in fields.values) TextEditingController(text: v)];
  return showDialog<List<String>>(context: c, builder: (c) => AlertDialog(title: Text(title),
    content: SingleChildScrollView(child: Column(children: [
      for (var i = 0; i < ctl.length; i++) TextField(controller: ctl[i], decoration: InputDecoration(labelText: fields.keys.elementAt(i)))])),
    actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(c, [for (final x in ctl) x.text.trim()]), child: const Text('Save'))]));
}
Future<T?> pick<T>(BuildContext c, String title, List<T> items, String Function(T) label) => showDialog<T>(context: c,
    builder: (c) => SimpleDialog(title: Text(title), children: [for (final i in items) SimpleDialogOption(onPressed: () => Navigator.pop(c, i), child: Text(label(i)))]));
String accName(Map a) => '${a['bank']} ${a['number']}';

Future<void> editAccount(BuildContext c, [Map? a]) async {
  final bank = a?['bank'] ?? await pick(c, 'Bank or wallet', senders.keys.toList(), (s) => s);
  if (bank == null || !c.mounted) return;
  final r = await ask(c, bank, {'Full account number': a?['number'] ?? '', 'Balance (ETB)': '${a?['bal'] ?? ''}'});
  if (r == null) return;
  final x = a ?? {'id': store.newId(), 'bank': bank, 'time': DateTime.now().toIso8601String()};
  x['number'] = r[0];
  x['bal'] = num_(r[1]);
  if (a == null) store.acc.add(x);
  store.save();
}

Future<void> scan(BuildContext c) async {
  if (store.acc.isEmpty) return editAccount(c);
  final img = await ImagePicker().pickImage(source: ImageSource.camera);
  if (img == null) return;
  final ocr = TextRecognizer();
  final text = (await ocr.processImage(InputImage.fromFilePath(img.path))).text;
  await ocr.close();
  final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
  final re = RegExp(r'\d[\d,]*\.\d{2}');
  double best(Iterable<String> ls) => ls.expand((l) => re.allMatches(l)).map((m) => num_(m[0]!)).fold(0.0, (a, b) => a > b ? a : b);
  var total = best(lines.where((l) => l.toUpperCase().contains('TOTAL') && !l.toUpperCase().contains('SUB')));
  if (total == 0) total = best(lines);
  if (!c.mounted) return;
  final r = await ask(c, 'Check receipt', {'Paid to': lines.isEmpty ? '' : lines.first, 'Total (ETB)': total == 0 ? '' : '$total'});
  if (r == null || num_(r[1]) <= 0 || !c.mounted) return;
  final a = await pick(c, 'Paid from', store.acc, (a) => accName(a));
  if (a == null || !c.mounted) return;
  final cat = await pick(c, 'Category', cats, (s) => s);
  store.addTx(a, -num_(r[1]), r[0], DateTime.now(), cat: cat ?? 'Other');
  store.save();
}

Widget txTile(BuildContext c, Map t) {
  final a = store.acc.firstWhere((a) => a['id'] == t['acc'], orElse: () => {'bank': '', 'number': ''});
  final up = t['amt'] > 0;
  return Card(child: ListTile(
    leading: CircleAvatar(child: Icon(up ? Icons.south_west : Icons.north_east, color: up ? green : red)),
    title: Text(t['who']), subtitle: Text('${a['bank']} · ${t['cat']}\n${t['date'].substring(0, 16).replaceFirst('T', ' ')}'),
    trailing: Text(money(t['amt']), style: TextStyle(color: up ? green : red, fontWeight: FontWeight.bold)),
    onTap: () async {
      final cat = await pick(c, 'Change category', cats, (s) => s);
      if (cat != null) { t['cat'] = cat; store.save(); }
    }));
}

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _Home();
}

class _Home extends ConsumerState<Home> with WidgetsBindingObserver {
  Timer? timer;
  int tab = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 30), (_) => sync(true));
    WidgetsBinding.instance.addPostFrameCallback((_) => sync(true));
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) sync(true);
  }
  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  Widget title(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 8), child: Text(t, style: Theme.of(context).textTheme.titleMedium));
  Future<void> sync([bool auto = false]) async {
    if (auto && store.d['auto'] != true) return;
    final msg = await store.sync(ask: !auto);
    if (mounted && (!auto || !msg.startsWith('0 '))) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  List<Widget> banks() => [
    title('My Banks'),
    for (final b in {for (final a in store.acc) a['bank']})
      Card(child: ExpansionTile(leading: CircleAvatar(child: Text(b[0])), title: Text(b), children: [
        for (final a in store.acc.where((a) => a['bank'] == b))
          ListTile(title: Text(a['number'].length > 4 ? '•••• ${a['number'].substring(a['number'].length - 4)}' : a['number']),
            subtitle: Text(money(a['bal'])), onTap: () => editAccount(context, a),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
              final ok = await pick(context, 'Delete this account and its transactions?', ['Delete', 'Keep'], (s) => s);
              if (ok == 'Delete') {
                (store.d['gone'] ??= []).addAll([for (final t in store.tx) if (t['acc'] == a['id']) t['id']]);
                store.removeAccount(a);
              }
            }))])),
    OutlinedButton.icon(onPressed: () => editAccount(context), icon: const Icon(Icons.add), label: const Text('Add account')),
  ];

  List<Widget> dashboard() {
    final diff = store.expense() - store.expense(1);
    final top = [...cats]..sort((a, b) => store.spent(b).compareTo(store.spent(a)));
    return [
      Container(padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(colors: [dark, green], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: DefaultTextStyle(style: const TextStyle(color: Colors.white),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Text('Hello ${store.d['name'] ?? ''} · Total balance'), const Spacer(), IconButton(color: Colors.white,
              icon: Icon(store.d['hide'] ? Icons.visibility_off : Icons.visibility),
              onPressed: () { store.d['hide'] = !store.d['hide']; store.save(); })]),
          Text(money(store.total), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
          Text('${store.acc.length} accounts'),
          const SizedBox(height: 12),
          Text('Income ${money(store.income())}\nExpenses ${money(store.expense())}\nNet ${money(store.income() - store.expense())}'),
        ]))),
      if (store.acc.isEmpty) const ListTile(title: Text('No accounts yet'), subtitle: Text('Tap the sync icon to read bank SMS, or add an account.')),
      ...banks(),
      if (store.tx.isNotEmpty) ...[
        title('Spending overview'),
        for (final k in top.where((k) => store.spent(k) > 0))
          ListTile(dense: true, title: Text('$k  ${money(store.spent(k))}'), subtitle: LinearProgressIndicator(value: store.spent(k) / store.expense())),
        Card(child: ListTile(leading: const Icon(Icons.lightbulb_outline),
            title: Text('Spending is ${money(diff.abs())} ${diff > 0 ? 'higher' : 'lower'} than last month'),
            subtitle: Text('Largest category: ${top.first}'))),
        title('Recent transactions'),
        for (final t in (store.tx.toList()..sort((a, b) => b['date'].compareTo(a['date']))).take(5)) txTile(context, t),
      ],
    ];
  }

  List<Widget> budgets() => [
    title('My budgets (tap to set)'),
    for (final k in cats) () {
      final limit = (store.budget[k] ?? 0).toDouble(), used = store.spent(k);
      final ratio = limit > 0 ? used / limit : 0.0;
      return Card(child: ListTile(title: Text(k),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${money(used)} of ${money(limit)} · left ${money(limit - used)} · ${(ratio * 100).round()}%'),
          Text('Month-end forecast: ${money(used / DateTime.now().day * DateUtils.getDaysInMonth(DateTime.now().year, DateTime.now().month))}'),
          LinearProgressIndicator(value: ratio.clamp(0.0, 1.0), color: ratio > 1 ? red : ratio > .8 ? Colors.orange : green)]),
        onTap: () async {
          final r = await ask(context, '$k budget', {'Monthly limit': '$limit'});
          if (r != null) { store.budget[k] = num_(r[0]); store.save(); }
        }));
    }(),
  ];

  List<Widget> reminders() => [
    title('Monthly utility reminders (9:00 AM)'),
    for (final r in store.rem) ListTile(leading: const Icon(Icons.alarm), title: Text(r['type']), subtitle: Text('Day ${r['day']} of each month'),
      trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
        await store.notes.cancel(r['id']); store.rem.remove(r); store.save(); })),
    FilledButton.icon(icon: const Icon(Icons.add), label: const Text('Add reminder'), onPressed: () async {
      final type = await pick(context, 'Utility', ['Electricity', 'Water', 'Internet', 'Phone', 'Rent', 'TV'], (s) => s);
      if (type == null || !mounted) return;
      final date = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 31)));
      // Days 29-31 are moved to 28 so no month is skipped.
      if (date != null) await store.addReminder(type, DateTime(date.year, date.month, date.day > 28 ? 28 : date.day));
    }),
  ];

  @override
  Widget build(BuildContext context) {
    ref.watch(provider);
    final pages = [
      dashboard(),
      [title('Transactions'), const Activity()],
      budgets(),
      [...insights(), ...extras(context)],
      settings(context, banks(), reminders()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Genzebe'), actions: [IconButton(onPressed: () => openNotifications(context),
          icon: Badge(isLabelVisible: (store.d['unread'] ?? 0) > 0, label: Text('${store.d['unread'] ?? 0}'), child: const Icon(Icons.notifications_outlined))), IconButton(onPressed: () => sync(), icon: const Icon(Icons.sync), tooltip: 'Read bank SMS')]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: pages[tab]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => scan(context), icon: const Icon(Icons.document_scanner), label: const Text('Scan receipt')),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(10), child: ClipRRect(borderRadius: BorderRadius.circular(30), child: NavigationBar(
        height: 64, backgroundColor: const Color(0xFF111827), indicatorColor: green, labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: [
        for (final n in const [('Home', Icons.home_outlined), ('Activity', Icons.swap_horiz), ('Budgets', Icons.pie_chart_outline), ('Insights', Icons.bar_chart), ('Settings', Icons.settings_outlined)])
          NavigationDestination(icon: Icon(n.$2, color: Colors.white), label: n.$1)])))),
    );
  }
}
