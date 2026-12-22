import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'home.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const SmartFinance());
}

final auth = FirebaseAuth.instance;

class SmartFinance extends StatefulWidget {
  const SmartFinance({super.key});
  @override
  State<SmartFinance> createState() => _App();
}

class _App extends State<SmartFinance> {
  bool dark = false;
  late final sessions = auth.authStateChanges();
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SmartFinance',
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: financeTheme(dark),
      home: StreamBuilder(
        stream: sessions,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          return s.data == null
              ? const Login()
              : Home(
                  key: ValueKey(s.data!.uid),
                  store: Store(s.data!.uid),
                  toggle: () => setState(() => dark = !dark),
                );
        },
      ),
    );
  }
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _Login();
}

class _Login extends State<Login> {
  String email = '', password = '', msg = '';
  bool signup = false, busy = false;
  Future<void> submit([bool reset = false]) async {
    setState(() {
      busy = true;
      msg = '';
    });
    try {
      if (reset) {
        await auth.sendPasswordResetEmail(email: email);
        msg = 'Confira seu e-mail.';
      } else if (signup) {
        await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      }
    } catch (e) {
      msg = 'Não foi possível continuar. Confira e-mail, senha e conexão.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.stacked_line_chart_rounded,
                    size: 52,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  Text(
                    'SmartFinance',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (v) => email = v.trim(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Senha'),
                    onChanged: (v) => password = v,
                    onSubmitted: busy ? null : (_) => submit(),
                  ),
                  Text(msg),
                  FilledButton(
                    onPressed: busy ? null : () => submit(),
                    child: Text(signup ? 'Criar conta' : 'Entrar'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => signup = !signup),
                    child: Text(signup ? 'Já tenho conta' : 'Criar uma conta'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => submit(true),
                    child: const Text('Esqueci minha senha'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

ThemeData financeTheme(bool dark) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xff007c65),
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: dark
        ? const Color(0xff101618)
        : const Color(0xfff4f6f8),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xff1c2428) : Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant.withValues(alpha: .5),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xff1c2428) : Colors.white,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xff1c2428) : Colors.white,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    useMaterial3: true,
  );
}
