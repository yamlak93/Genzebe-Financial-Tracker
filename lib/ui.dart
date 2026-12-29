import 'package:flutter/material.dart';

const forest = Color(0xFF0F4D38), leaf = Color(0xFF16A34A);
VoidCallback? goHome;
TextStyle strong(double s, [Color? c]) => TextStyle(fontSize: s, fontWeight: FontWeight.w700, color: c);
const muted = TextStyle(fontSize: 12, color: Colors.grey);

Widget backdrop(BuildContext c, Widget child) {
  final dark = Theme.of(c).brightness == Brightness.dark;
  return Container(decoration: BoxDecoration(color: Theme.of(c).scaffoldBackgroundColor, gradient: dark ? null : const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .28, .85, 1],
      colors: [Color(0xFF9DC3B3), Color(0xFFF4F6F5), Color(0xFFF4F6F5), Color(0xFFEAFBE4)])), child: child);
}
Widget header(BuildContext c, String title, [Widget? action]) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(children: [
  IconButton.filledTonal(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.canPop(c) ? Navigator.pop(c) : goHome?.call()),
  const SizedBox(width: 10), Text(title, style: strong(20)), const Spacer(), if (action != null) action]));
Widget box(Widget child) => Card(margin: const EdgeInsets.symmetric(vertical: 6), child: Padding(padding: const EdgeInsets.all(14), child: child));
Widget section(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 12, 2, 2), child: Text(t.toUpperCase(), style: muted));
Widget pill(String t) => Chip(label: Text(t, style: const TextStyle(fontSize: 12)), side: BorderSide.none, shape: const StadiumBorder());
Widget banner(List<Widget> children) => Container(width: double.infinity, padding: const EdgeInsets.all(18), margin: const EdgeInsets.symmetric(vertical: 8),
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [forest, leaf])),
  child: DefaultTextStyle(style: const TextStyle(color: Colors.white), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children)));
Widget bigButton(String t, VoidCallback f) => SizedBox(width: double.infinity, child: FilledButton(onPressed: f,
  style: FilledButton.styleFrom(backgroundColor: leaf, padding: const EdgeInsets.all(15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), child: Text(t)));

Future<T?> _sheet<T>(BuildContext c, String title, List<Widget> Function(BuildContext) body) => showModalBottomSheet<T>(
  context: c, isScrollControlled: true, showDragHandle: true,
  builder: (s) => Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(s).viewInsets.bottom + 20),
    child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: strong(20, leaf)), const SizedBox(height: 12), ...body(s)]))));

/// Styled form. Returns null when dismissed.
Future<List<String>?> ask(BuildContext c, String title, Map<String, String> fields) {
  final ctl = [for (final v in fields.values) TextEditingController(text: v)];
  return _sheet(c, title, (s) => [
    for (var i = 0; i < ctl.length; i++) Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: ctl[i],
      keyboardType: RegExp('amount|balance|limit|target|saved|number', caseSensitive: false).hasMatch(fields.keys.elementAt(i))
          ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(labelText: fields.keys.elementAt(i), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))))),
    bigButton('Save', () => Navigator.pop(s, [for (final x in ctl) x.text.trim()])),
  ]);
}
Future<T?> pick<T>(BuildContext c, String title, List<T> items, String Function(T) label) => _sheet<T>(c, title, (s) => [
  for (final i in items) Card(child: ListTile(title: Text(label(i)), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(s, i)))]);
