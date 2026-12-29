import 'package:flutter/material.dart';
import 'data.dart';
import 'main.dart';
import 'ui.dart';

class Budgets extends StatefulWidget {
  const Budgets({super.key});
  @override
  State<Budgets> createState() => _Budgets();
}
class _Budgets extends State<Budgets> {
  String f = 'All Categories';
  static const look = {'Food': (Icons.shopping_basket, Colors.orange), 'Transport': (Icons.directions_car, Colors.blue),
    'Shopping': (Icons.shopping_bag, Colors.purple), 'Utilities': (Icons.bolt, Colors.teal), 'Other': (Icons.category, Colors.pink)};
  Future<void> edit(String k) async {
    final r = await ask(context, '$k budget', {'Monthly limit (ETB)': '${store.budget[k] ?? ''}'});
    if (r != null) { store.budget[k] = num_(r[0]); store.save(); }
  }
  Widget bar(double v, Color color) => Padding(padding: const EdgeInsets.symmetric(vertical: 6),
      child: LinearProgressIndicator(value: v.clamp(0.0, 1.0), color: color, minHeight: 8, borderRadius: BorderRadius.circular(8)));
  @override
  Widget build(BuildContext c) {
    final n = DateTime.now(), left = DateUtils.getDaysInMonth(n.year, n.month) - n.day + 1;
    final total = cats.fold(0.0, (double s, k) => s + (store.budget[k] ?? 0));
    final used = cats.where((k) => (store.budget[k] ?? 0) > 0).fold(0.0, (double s, k) => s + store.spent(k));
    final forecast = used / n.day * DateUtils.getDaysInMonth(n.year, n.month);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      header(c, 'Budgets', IconButton.filledTonal(icon: const Icon(Icons.add), onPressed: () async {
        final k = await pick(c, 'Category', cats, (s) => s);
        if (k != null && mounted) edit(k);
      })),
      box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Total Monthly Budget'),
        Text(money(total), style: strong(30, leaf)),
        Text('Spent: ${money(used)} • Remaining: ${money(total - used)}', style: muted),
        bar(total > 0 ? used / total : 0, leaf),
        Text('$left days left', style: muted),
        Text('💡 Daily limit: ${money((total - used) > 0 ? (total - used) / left : 0)}\n📈 Month-end forecast: ${money(forecast)}', style: muted),
      ])),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final x in ['All Categories', ...cats])
        Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(x), selected: f == x, onSelected: (_) => setState(() => f = x)))])),
      for (final k in cats.where((k) => f == 'All Categories' || f == k)) () {
        final limit = (store.budget[k] ?? 0).toDouble(), s = store.spent(k), r = limit > 0 ? s / limit : 0.0;
        final color = r > 1 ? Colors.red : r >= .75 ? Colors.orange : leaf;
        return InkWell(onTap: () => edit(k), child: box(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(backgroundColor: look[k]!.$2.withOpacity(.15), child: Icon(look[k]!.$1, color: look[k]!.$2)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Text(k, style: strong(15)), const Spacer(), Text('${(r * 100).round()}% Used', style: strong(12, color))]),
            bar(r, color),
            Row(children: [Text('Spent: ${money(s)}', style: muted), const Spacer(), Text('Left: ${money(limit - s)}', style: muted)]),
            Text('Limit: ${money(limit)}', style: muted),
          ])),
        ])));
      }(),
    ]);
  }
}
