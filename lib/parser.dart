class Sms {
  final bool credit;
  final double amount;
  final double? balance;
  final String? name;
  Sms(this.credit, this.amount, this.balance, this.name);
}

/// Last digits of the user's own account, never the other person's.
String? ownAccount(String body) => _r(r'your account\D{0,12}\d+[*x]+(\d{3,})').firstMatch(body)?.group(1);

RegExp _r(String p) => RegExp(p, caseSensitive: false);
const _n = r'(\d[\d,]*(?:\.\d+)?)';
const _money = '(?:(?:ETB|Birr)\\.?\\s*-?\\s*$_n|$_n\\s*(?:ETB|Birr)\\b)';
double _v(Match m) => double.parse((m.group(1) ?? m.group(2))!.replaceAll(',', ''));

Sms? parseSms(String body) {
  final t = body.replaceAll(_r(r'\s+'), ' ');
  if (_r(r'\b(otp|verification code|failed|unsuccessful)\b').hasMatch(t)) return null;
  final c = _r(r'credited|received|deposit').firstMatch(t)?.start;
  final d = _r(r'debited|transferr?ed|paid|withdr|sent|purchase|recharg').firstMatch(t)?.start;
  if (c == null && d == null) return null;
  final credit = d == null || (c != null && c < d);
  double? amount, balance;
  var end = 0;
  for (final m in _r(_money).allMatches(t)) {
    final before = t.substring(m.start - 30 > end ? m.start - 30 : end, m.start).toLowerCase();
    end = m.end;
    if (before.contains('balance')) {
      balance ??= _v(m);
    } else if (!_r(r'\b(charge|fee|vat|tax)').hasMatch(before)) {
      amount ??= _v(m);
    }
  }
  // Money that left the account includes fees when the bank states a total.
  final total = _r('total (?:amount )?of $_money').firstMatch(t);
  if (!credit && total != null) amount = _v(total);
  if (amount == null) return null;
  // Airtime you receive is not money. Buying it counts only when a wallet or bank balance is stated.
  if (_r('airtime|recharg').hasMatch(t) && (credit || balance == null)) return null;
  // Awash lists charges without a currency: "Commission 3.50 and VAT 0.53".
  if (!credit && total == null) {
    for (final m in _r('\\b(?:commission|vat) $_n').allMatches(t)) {
      amount = amount! + double.parse(m.group(1)!.replaceAll(',', ''));
    }
    amount = (amount! * 100).round() / 100;
  }
  // CBE puts the other person's name in brackets after their account number.
  String? name = _r(r'\b(?:from|to) account \S+ ?\(([^)]+)\)').firstMatch(t)?.group(1);
  final head = t.split(_r('balance')).first;
  for (final key in name != null ? const <String>[] : credit ? ['from', 'by'] : ['purchased from', 'paid to', 'to', 'at']) {
    name = _r('\\b$key (?!your\\b|account\\b|our\\b)(?:\\d{3,} ?- ?)?([A-Za-z][A-Za-z .&\'/]{1,40}?)(?= ?(?:\\(|,|\\.(?: |\$)| on\\b| at\\b| with\\b| for\\b| from\\b| ETB\\b|\\d|\$))')
        .firstMatch(head)?.group(1)?.trim();
    if (name != null) break;
  }
  return Sms(credit, amount, balance, name);
}
