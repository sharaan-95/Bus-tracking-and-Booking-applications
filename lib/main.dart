import 'package:flutter/material.dart';
import 'data.dart';
import 'screens/home.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => MaterialApp(
          title: 'Bus India',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: const Color(0xFF00695C)),
          darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF00695C), brightness: Brightness.dark),
          themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
          home: const Splash(),
        ),
      );
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await Future.wait([store.load(), Future.delayed(const Duration(seconds: 1))]);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Home()));
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.directions_bus, size: 96),
            Text('Bus India', style: TextStyle(fontSize: 32)),
          ]),
        ),
      );
}
