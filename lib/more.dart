import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'data.dart';
import 'main.dart';

Widget period(BuildContext c) {
  final n = DateTime.now();
  void apply(String label, DateTime? a, DateTime? b) {
    store.label = label;
    store.from = a;
    store.to = b;
    store.save();
  }
  return Wrap(spacing: 8, children: [
    for (final p in [('This month', DateTime(n.year, n.month), null), ('Last month', DateTime(n.year, n.month - 1), DateTime(n.year, n.month)),
        ('3 months', DateTime(n.year, n.month - 2), null), ('All', DateTime(2000), null)])
      ChoiceChip(label: Text(p.$1), selected: store.label == p.$1, onSelected: (_) => apply(p.$1, p.$2, p.$3)),
    ChoiceChip(label: const Text('Custom'), selected: store.label == 'Custom', onSelected: (_) async {
      final r = await showDateRangePicker(context: c, firstDate: DateTime(2000), lastDate: n);
      if (r != null) apply('Custom', r.start, DateTime(r.end.year, r.end.month, r.end.day + 1));
    }),
  ]);
}

void openNotifications(BuildContext c) {
  store.d['unread'] = 0;
  store.save();
  Navigator.push(c, MaterialPageRoute(builder: (_) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      if ((store.d['log'] ?? []).isEmpty) const Text('No notifications yet'),
      for (final n in store.d['log'] ?? []) Card(child: ListTile(leading: const Icon(Icons.notifications_active_outlined, color: green),
          title: Text(n['title']), subtitle: Text('${n['body']}\n${n['time']}'))),
    ]))));
}

Future<void> exportPdf() async {
  final deep = PdfColor.fromInt(0xFF14532D), light = PdfColor.fromInt(0xFFDCFCE7), bright = PdfColor.fromInt(0xFF16A34A);
  String safe(Object? s) => '$s'.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
  final list = store.ranged..sort((a, b) => b['date'].compareTo(a['date']));
  final inc = list.where((t) => t['amt'] > 0).fold(0.0, (double s, t) => s + t['amt']);
  final exp = list.where((t) => t['amt'] < 0).fold(0.0, (double s, t) => s - t['amt']);
  pw.Widget box(String label, double v) => pw.Expanded(child: pw.Container(margin: const pw.EdgeInsets.all(4), padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(color: light, borderRadius: pw.BorderRadius.circular(8)),
      child: pw.Column(children: [pw.Text(label), pw.Text('ETB ${v.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: deep))])));
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(maxPages: 500, footer: (c) => pw.Text('Page ${c.pageNumber} of ${c.pagesCount}'), build: (_) => [
    pw.Container(width: double.infinity, padding: const pw.EdgeInsets.all(18),
      decoration: pw.BoxDecoration(color: deep, borderRadius: pw.BorderRadius.circular(10)),
      child: pw.Text('Genzebe Financial Tracker\n${safe(store.d['name'] ?? '')} - ${store.label}', style: const pw.TextStyle(color: PdfColors.white, fontSize: 18))),
    pw.SizedBox(height: 10),
    pw.Row(children: [box('Income', inc), box('Expenses', exp), box('Net', inc - exp)]),
    pw.SizedBox(height: 10),
    for (final k in cats) pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2), child: pw.Row(children: [
      pw.SizedBox(width: 80, child: pw.Text(k)),
      pw.Container(width: exp > 0 ? 300 * store.rangeSpent(k) / exp : 0, height: 10, color: bright),
      pw.Text('  ETB ${store.rangeSpent(k).toStringAsFixed(2)}'),
    ])),
    pw.SizedBox(height: 14),
    pw.TableHelper.fromTextArray(
      headers: ['Date', 'Description', 'Category', 'Amount (ETB)'],
      data: [for (final t in list) [t['date'].substring(0, 10), safe(t['who']), t['cat'], t['amt'].toStringAsFixed(2)]],
      headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold),
      headerDecoration: pw.BoxDecoration(color: bright),
      oddRowDecoration: pw.BoxDecoration(color: light),
      cellAlignments: {3: pw.Alignment.centerRight},
    ),
  ]));
  await Printing.sharePdf(bytes: await doc.save(), filename: 'genzebe_report.pdf');
}
