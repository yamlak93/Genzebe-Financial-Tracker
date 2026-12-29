import 'package:flutter/material.dart';
import 'lock_screen.dart';
import 'main.dart';

class SignUp extends StatefulWidget {
  const SignUp({super.key});
  @override
  State<SignUp> createState() => _SignUp();
}
class _SignUp extends State<SignUp> {
  final f = List.generate(4, (_) => TextEditingController());
  String error = '';
  void submit() {
    final v = [for (final x in f) x.text.trim()];
    if (v[0].isEmpty || v[3].isEmpty || !RegExp(r'^\d{6}$').hasMatch(v[1]) || v[1] != v[2]) {
      setState(() => error = 'Fill every field. PINs must match and have 6 digits.');
      return;
    }
    store.d['name'] = v[0];
    store.d['answer'] = hash(v[3].toLowerCase());
    set('pin', hash(v[1]));
  }
  @override
  Widget build(BuildContext c) => Scaffold(appBar: AppBar(title: const Text('Create your account')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.lock_person, size: 72, color: green),
      for (var i = 0; i < 4; i++) TextField(controller: f[i], obscureText: i == 1 || i == 2,
          keyboardType: i == 1 || i == 2 ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: ['Your name', '6-digit PIN', 'Repeat PIN', 'Recovery: your birth town?'][i])),
      Text(error, style: const TextStyle(color: red)),
      FilledButton(onPressed: submit, child: const Text('Create account')),
    ]));
}

