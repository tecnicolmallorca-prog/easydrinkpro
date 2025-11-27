import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

// Pantallas
import 'screens/login_screen.dart';
import 'screens/event_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'EasyDrink Pro',
      // Usamos home con AuthGate para decidir la pantalla inicial según auth
      home: const AuthGate(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/event_screens': (context) => const EventScreen(),
      },
      onUnknownRoute: (settings) {
        return MaterialPageRoute(
          builder: (context) => const Scaffold(
            body: Center(
              child: Text(
                'Ruta no encontrada. Volviendo al login…',
                style: TextStyle(color: Colors.white),
              ),
            ),
            backgroundColor: Colors.black,
          ),
          settings: const RouteSettings(name: '/login'),
        );
      },
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
        appBarTheme: const AppBarTheme(backgroundColor: Colors.black),
      ),
    );
  }
}

/// Widget que decide la pantalla inicial según el estado de autenticación.
/// - Si hay usuario autenticado muestra EventScreen.
/// - Si no, muestra LoginScreen.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Mientras se determina el estado mostramos un loader
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.black,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Si hay usuario autenticado, vamos al Panel Organizador
        if (snapshot.hasData && snapshot.data != null) {
          return const EventScreen();
        }

        // Si no hay usuario, mostramos el login
        return const LoginScreen();
      },
    );
  }
}
