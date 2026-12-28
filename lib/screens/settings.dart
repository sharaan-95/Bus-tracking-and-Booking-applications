import 'package:flutter/material.dart';
import '../data.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final url = TextEditingController(text: store.server);

  final name = TextEditingController(), pass = TextEditingController();

  Future<void> _auth(bool register) async {
    String msg = 'Logged in';
    try {
      await store.login(name.text.trim(), pass.text, register: register);
      pass.clear();
    } catch (e) {
      msg = '$e';
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    name.dispose();
    pass.dispose();
    url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListenableBuilder(
          listenable: store,
          builder: (_, __) => ListView(padding: const EdgeInsets.all(16), children: [
            TextField(
              controller: url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                  labelText: 'Tracking server URL',
                  hintText: 'http://192.168.1.10:3000 (empty = simulation)'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                await store.settings(url: url.text.trim().replaceAll(RegExp(r'/+$'), ''));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
                }
              },
              child: const Text('Save'),
            ),
            SwitchListTile(
                title: const Text('Dark mode'),
                value: store.dark,
                onChanged: (v) => store.settings(isDark: v)),
            const Divider(),
            if (store.token.isNotEmpty)
              ListTile(
                  title: Text('Signed in as ${store.user}'),
                  trailing: TextButton(onPressed: store.logout, child: const Text('Log out')))
            else ...[
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Username')),
              TextField(controller: pass, obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (8+ characters)')),
              const SizedBox(height: 12),
              OverflowBar(spacing: 8, children: [
                FilledButton(onPressed: () => _auth(false), child: const Text('Log in')),
                OutlinedButton(onPressed: () => _auth(true), child: const Text('Register')),
              ]),
            ],
          ]),
        ),
      );
}
