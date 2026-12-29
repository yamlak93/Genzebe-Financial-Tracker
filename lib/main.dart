import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'data.dart';
import 'extra.dart';
import 'more.dart';
import 'design.dart';
import 'receipt.dart';
import 'ui.dart';
import 'budgets_screen.dart';
export 'ui.dart' show ask, pick;
import 'screens.dart';

final store = Store();
final provider = ChangeNotifierProvider((_) => store);
const green = Color(0xFF16A34A), dark = Color(0xFF14532D), red = Color(0xFFDC2626);
String money(num v) => store.d['hide'] ? '••••' : '${v.toStringAsFixed(2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+\.)'), (_) => ',')} ETB';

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
  final found = parseReceipt(text);
  if (!c.mounted) return;
  final r = await ask(c, 'Check receipt', {'Paid to': found.payee, 'Total amount (ETB)': found.total == 0 ? '' : '${found.total}'});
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
    goHome = () => setState(() => tab = 0);
    final pages = [
      home(context, () => sync(), (i) => setState(() => tab = i)),
      [title('Transactions'), const Transactions()],
      [const Budgets()],
      insights(context),
      settings(context, banks(), reminders()),
    ];
    return Scaffold(
      body: backdrop(context, SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: pages[tab]))),
      floatingActionButton: FloatingActionButton(onPressed: () => scan(context), tooltip: 'Scan receipt', child: const Icon(Icons.document_scanner)),
      bottomNavigationBar: SafeArea(child: Container(margin: const EdgeInsets.fromLTRB(48, 4, 48, 12),
        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(32)),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final (i, icon) in const [Icons.home_outlined, Icons.swap_horiz, Icons.pie_chart_outline, Icons.bar_chart, Icons.settings_outlined].indexed)
            InkWell(onTap: () => setState(() => tab = i), child: SizedBox(width: 48, height: 56, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: tab == i ? const Color(0xFF86EFAC) : Colors.grey),
              CircleAvatar(radius: 2.5, backgroundColor: tab == i ? const Color(0xFF86EFAC) : Colors.transparent),
            ]))),
        ]))),
    );
  }
}
