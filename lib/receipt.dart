class Receipt {
  final String payee;
  final double total;
  Receipt(this.payee, this.total);
}

RegExp _r(String p) => RegExp(p, caseSensitive: false);

Receipt parseReceipt(String text) {
  final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final money = _r(r'(?<![\d.])(\d{1,3}(?:,\d{3})+|\d+)(\.\d{1,2})?(?![\d.])');
  final skip = _r(r'\btin\b|\btel\b|phone|change|sub ?total|\bdate\b|invoice|ref|\bno\b|recharge');
  List<double> amounts(String l, bool whole) => [for (final m in money.allMatches(l))
    if (whole || m[2] != null) double.parse(m[0]!.replaceAll(',', ''))];
  var total = 0.0;
  for (final key in [r'grand total', r'\btotal\b|amount due|net pay|total paid', r'\bamount\b|\betb\b|\bbirr\b']) {
    for (var i = 0; i < lines.length && total == 0; i++) {
      if (!_r(key).hasMatch(lines[i]) || skip.hasMatch(lines[i])) continue;
      var found = amounts(lines[i], true);
      if (found.isEmpty && i + 1 < lines.length) found = amounts(lines[i + 1], true);
      if (found.isNotEmpty) total = found.last;
    }
  }
  if (total == 0) {
    for (final l in lines.where((l) => !skip.hasMatch(l))) {
      for (final v in amounts(l, false)) { if (v > total) total = v; }
    }
  }
  var payee = '';
  for (var i = 0; i < lines.length && payee.isEmpty; i++) {
    final m = _r(r'^(?:paid to|receiver(?: name)?|merchant|to)\b\s*[:\-]?\s*(.*)').firstMatch(lines[i]);
    if (m != null) payee = m[1]!.isNotEmpty ? m[1]! : (i + 1 < lines.length ? lines[i + 1] : '');
  }
  if (payee.isEmpty) {
    payee = lines.firstWhere((l) => _r(r'[a-z]{3}').hasMatch(l) && !_r(r'receipt|invoice|cash|welcome|\btin\b|\btel\b|date|fs no').hasMatch(l), orElse: () => '');
  }
  return Receipt(payee, total);
}
