import 'package:flutter/material.dart';
import 'data.dart';
import 'extra.dart';
import 'main.dart';
import 'more.dart';
import 'ui.dart';

class Trend extends CustomPainter {
  final List<double> v;
  Trend(this.v);
  @override
  void paint(Canvas c, Size s) {
    final max = v.fold(1.0, (double a, b) => a > b ? a : b);
    Offset at(int i) => Offset(i * s.width / (v.length - 1), s.height - 6 - (s.height - 12) * v[i] / max);
    final path = Path()..moveTo(0, at(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = at(i - 1), b = at(i), mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    c.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = Colors.white);
    for (var i = 0; i < v.length; i++) { c.drawCircle(at(i), 4, Paint()..color = Colors.white); }
  }
  @override
  bool shouldRepaint(Trend old) => true;
}

List<Widget> insights(BuildContext c) {
  final n = DateTime.now(), now = store.expense(), last = store.expense(1);
  final total = cats.fold(0.0, (double s, k) => s + store.rangeSpent(k));
  final days = DateUtils.getDaysInMonth(n.year, n.month), goals = store.d['goals'] ??= [];
  const names = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  Widget figure(String t, double v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t), Text(money(v), style: strong(18, Colors.white))]));
  return [
    header(c, 'Insights'),
    period(c),
    banner([
      Text('Monthly Comparison', style: strong(16, Colors.white)),
      Row(children: [figure('This Month', now), figure('Last Month', last)]),
      if (last > 0) Text('Change: ${((now - last) / last * 100).toStringAsFixed(1)}%'),
      const SizedBox(height: 10),
      SizedBox(height: 90, width: double.infinity, child: CustomPaint(painter: Trend([for (var i = 6; i >= 0; i--) store.expense(i)]))),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 6; i >= 0; i--) Text(names[DateTime(n.year, n.month - i).month - 1])]),
    ]),
    box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Category Breakdown', style: strong(16)),
      Text('${money(total)} Spent', style: strong(20)),
      for (final k in cats) Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
        SizedBox(width: 80, child: Text(k, style: muted)),
        Expanded(child: LinearProgressIndicator(minHeight: 10, color: forest, value: total > 0 ? store.rangeSpent(k) / total : 0)),
        const SizedBox(width: 8), Text(money(store.rangeSpent(k)), style: strong(11)),
      ])),
    ])),
    box(ListTile(title: Text('📈 Spending Forecast', style: strong(15)),
        subtitle: Text('${money(now / n.day)} per day, about ${money(now / n.day * days)} by month end.\nMoney health score: ${health()}/100'))),
    box(ListTile(title: Text('🔁 Recurring Payments', style: strong(15)), subtitle: Text(recurring().isEmpty ? 'None detected yet' : recurring().join('\n')))),
    box(Column(children: [
      ListTile(title: Text('🎯 Savings Goals', style: strong(15)), trailing: IconButton(icon: const Icon(Icons.add), onPressed: () async {
        final r = await ask(c, 'Savings goal', {'Name': '', 'Target (ETB)': ''});
        if (r != null && num_(r[1]) > 0) { goals.add({'name': r[0], 'target': num_(r[1]), 'saved': 0.0}); store.save(); }
      })),
      for (final g in goals) ListTile(title: Text('${g['name']}: ${money(g['saved'])} of ${money(g['target'])}'),
        subtitle: LinearProgressIndicator(value: (g['saved'] / g['target']).clamp(0.0, 1.0).toDouble()),
        onTap: () async {
          final r = await ask(c, g['name'], {'Saved so far': '${g['saved']}'});
          if (r != null) { g['saved'] = num_(r[0]); store.save(); }
        },
        onLongPress: () { goals.remove(g); store.save(); }),
    ])),
  ];
}
