import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzd;
import 'package:timezone/timezone.dart' as tz;

const senders = <String, String>{
  'Commercial Bank of Ethiopia':'CBE,889','Bank of Abyssinia':'BOA','Awash Bank':'AwashBank','Dashen Bank':'DashenBank,DBSuperApp',
  'Zemen Bank':'ZemenBank','Wegagen Bank':'WegagenBank','Hibret Bank':'HibretBank,UnitedBank,8818','Nib International Bank':'NIB',
  'Cooperative Bank of Oromia':'CBO','Oromia Bank':'OromiaBank,OIB','Lion International Bank':'AnbesaBank,LIB','Bunna Bank':'BunnaBank',
  'Berhan Bank':'BerhanBank','Addis International Bank':'AddisBank','Abay Bank':'ABAYBANK','Enat Bank':'ENATBANK','Amhara Bank':'AMHARABANK',
  'Ahadu Bank':'AhaduBank','Hijra Bank':'HIJRABANK','ZamZam Bank':'ZamZamBank','Tsehay Bank':'TsehayBank','Tsedey Bank':'TsedeyBank',
  'Global Bank Ethiopia':'GBE,DGB','Gadaa Bank':'GadaaBank','Siket Bank':'SiketBank','Goh Betoch Bank':'GOHBANK','Rammis Bank':'RAMMISBANK',
  'Sidama Bank':'SidamaBank,Sidama','Omo Bank':'OmoBank','Shabelle Bank':'ShabelleBank',
  'Telebirr':'127,Telebirr,251127','CBE Birr':'CBEBirr','M-PESA':'MPESA','COOPay':'COOPayEBIRR,836','Kaafi eBirr':'EBIRR,602',
  'Kacha':'677,914,Kacha','NIB eBirr':'9472',
};
const cats = ['Food','Transport','Shopping','Utilities','Other'];
String _norm(String s) => s.replaceAll(RegExp(r'[\s\-+]'), '').toUpperCase();
double num_(String s) => double.tryParse(s.replaceAll(',', '')) ?? 0;

class Store extends ChangeNotifier {
  Map<String, dynamic> d = {'acc': [], 'tx': [], 'budget': {}, 'rem': [], 'dark': false, 'hide': false};
  final notes = FlutterLocalNotificationsPlugin();
  late SharedPreferences _p;
  String label = 'This month';
  DateTime? from = DateTime(DateTime.now().year, DateTime.now().month), to;
  List get ranged => tx.where((t) { final x = DateTime.parse(t['date']); return (from == null || !x.isBefore(from!)) && (to == null || x.isBefore(to!)); }).toList();
  double rangeSpent(String c) => ranged.where((t) => t['amt'] < 0 && t['cat'] == c).fold(0.0, (double s, t) => s - t['amt']);
  void log(String title, String body) {
    final list = d['log'] ??= [];
    list.insert(0, {'title': title, 'body': body, 'time': DateTime.now().toString().substring(0, 16)});
    if (list.length > 100) list.removeLast();
    d['unread'] = (d['unread'] ?? 0) + 1;
  }
  void checkDue() {
    final n = DateTime.now();
    for (final r in rem) {
      final key = '${n.year}-${n.month}';
      if (n.day >= r['day'] && r['seen'] != key) { r['seen'] = key; log('Bill due', '${r['type']} bill, day ${r['day']}'); }
    }
  }
  List get acc => d['acc'];
  List get tx => d['tx'];
  List get rem => d['rem'];
  Map get budget => d['budget'];

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    final s = _p.getString('db');
    if (s != null) d = jsonDecode(s);
    tzd.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Addis_Ababa'));
    await notes.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  }

  void save() { _p.setString('db', jsonEncode(d)); notifyListeners(); }
  String newId() => DateTime.now().microsecondsSinceEpoch.toString();
  double get total => acc.fold(0.0, (s, a) => s + a['bal']);
  Iterable month(int back) {
    final n = DateTime.now(), m = DateTime(n.year, n.month - back);
    return tx.where((t) { final x = DateTime.parse(t['date']); return x.year == m.year && x.month == m.month; });
  }
  double income([int b = 0]) => month(b).where((t) => t['amt'] > 0).fold(0.0, (s, t) => s + t['amt']);
  double expense([int b = 0]) => month(b).where((t) => t['amt'] < 0).fold(0.0, (s, t) => s - t['amt']);
  double spent(String c) => month(0).where((t) => t['amt'] < 0 && t['cat'] == c).fold(0.0, (s, t) => s - t['amt']);

  void addTx(Map a, double amt, String who, DateTime at, {String? id, String cat = 'Other', double? bal}) {
    tx.add({'id': id ?? newId(), 'acc': a['id'], 'amt': amt, 'who': who, 'cat': cat, 'date': at.toIso8601String()});
    a['bal'] = bal ?? a['bal'] + amt;
    a['time'] = at.toIso8601String();
  }

  void removeAccount(Map a) { tx.removeWhere((t) => t['acc'] == a['id']); acc.remove(a); save(); }

  Future<String> sync({bool ask = true}) async {
    if (!(ask ? await Permission.sms.request().isGranted : await Permission.sms.isGranted)) return 'SMS permission denied';
    final msgs = await SmsQuery().querySms(kinds: [SmsQueryKind.inbox]);
    msgs.sort((a, b) => (a.date ?? DateTime(0)).compareTo(b.date ?? DateTime(0)));
    final seen = {...tx.map((t) => t['id']), ...?d['gone']};
    var added = 0;
    final review = [];
    for (final m in msgs) {
      final from = _norm(m.address ?? ''), body = m.body ?? '', id = 'sms${m.id}';
      final bank = senders.keys.where((k) => senders[k]!.split(',').any((s) => _norm(s) == from)).firstOrNull;
      if (bank == null || seen.contains(id) || !(d['banks']?.contains(bank) ?? true)) continue;
      final credit = RegExp(r'credited|received|deposit', caseSensitive: false).hasMatch(body);
      final debit = RegExp(r'debited|transferr?ed|paid|withdr|sent|purchase', caseSensitive: false).hasMatch(body);
      final amt = RegExp(r'(?:ETB|Birr)\.?\s*([\d,]+(?:\.\d+)?)', caseSensitive: false).firstMatch(body);
      if ((!credit && !debit) || amt == null) { review.add({'from': m.address, 'body': body}); continue; }
      final low = body.toLowerCase();
      final cat = RegExp('fuel|ride|taxi|total energies').hasMatch(low) ? 'Transport' : RegExp('telecom|electric|water|airtime').hasMatch(low) ? 'Utilities'
          : RegExp('restaurant|cafe|hotel|food').hasMatch(low) ? 'Food' : RegExp('market|shop|store').hasMatch(low) ? 'Shopping' : 'Other';
      final who = RegExp(r'\b(?:to|from)\s+([A-Z][A-Za-z ]{2,30}?)(?=\s+(?:on|at|with|for)\b|[,.(])').firstMatch(body)?.group(1);
      final bal = RegExp(r'balance[^\d]{0,30}([\d,]+(?:\.\d+)?)', caseSensitive: false).firstMatch(body);
      final end = RegExp(r'\d\*+(\d{3,})').firstMatch(body)?.group(1);
      var a = acc.where((a) => a['bank'] == bank && (end == null || a['number'].endsWith(end))).firstOrNull;
      if (a == null) { a = {'id': newId(), 'bank': bank, 'number': end ?? '', 'bal': 0.0, 'time': ''}; acc.add(a); }
      addTx(a, num_(amt.group(1)!) * (credit ? 1 : -1), who ?? (credit ? 'Money received' : 'Payment'), m.date ?? DateTime.now(),
          id: id, cat: cat, bal: bal == null ? null : num_(bal.group(1)!));
      added++;
    }
    d['review'] = review.reversed.take(30).toList();
    for (var i = 0; i < cats.length; i++) {
      final k = cats[i], limit = budget[k] ?? 0, key = '$k${DateTime.now().month}';
      if (limit > 0 && spent(k) >= limit * .8 && !(d['warned'] ??= []).contains(key)) {
        await notes.show(i, 'Budget alert', '$k has used ${(spent(k) / limit * 100).round()}% of its budget',
            const NotificationDetails(android: AndroidNotificationDetails('budget', 'Budget alerts')));
        d['warned'].add(key);
        log('Budget alert', '$k is at ${(spent(k) / limit * 100).round()}%');
      }
    }
    if (added > 0) log('SMS sync', '$added new transactions');
    checkDue();
    save();
    return '$added new transactions';
  }

  Future<void> addReminder(String type, DateTime date) async {
    await notes.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    var at = tz.TZDateTime(tz.local, date.year, date.month, date.day, 9);
    if (at.isBefore(tz.TZDateTime.now(tz.local))) at = tz.TZDateTime(tz.local, date.year, date.month + 1, date.day, 9);
    await notes.zonedSchedule(id, 'Genzebe reminder', 'Your $type bill is due', at,
        const NotificationDetails(android: AndroidNotificationDetails('bills', 'Bill reminders')),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime);
    rem.add({'id': id, 'type': type, 'day': date.day});
    save();
  }
}
