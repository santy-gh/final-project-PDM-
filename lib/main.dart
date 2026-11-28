import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/lobby_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const TicTacToeApp());
}

/// Widget raíz de la aplicación con tema oscuro moderno y redirección por sesión.
class TicTacToeApp extends StatelessWidget {
  const TicTacToeApp({
    super.key,
    this.authStateStream,
  });

  /// Permite inyectar un stream personalizado en pruebas de widgets.
  final Stream<User?>? authStateStream;

  static const Color _background = Color(0xFF0B0F19);
  static const Color _surface = Color(0xFF151C2C);
  static const Color _primary = Color(0xFF38BDF8);
  static const Color _secondary = Color(0xFF818CF8);
  static const Color _error = Color(0xFFFB7185);
  static const Color _onBackground = Color(0xFFF1F5F9);

  @override
  Widget build(BuildContext context) {
    final colorScheme = const ColorScheme.dark(
      primary: _primary,
      onPrimary: _background,
      secondary: _secondary,
      onSecondary: _background,
      surface: _surface,
      onSurface: _onBackground,
      error: _error,
      onError: _background,
    );

    return MaterialApp(
      title: 'Tic Tac Toe',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _background,
        appBarTheme: const AppBarTheme(
          backgroundColor: _background,
          foregroundColor: _onBackground,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: AuthGate(
        authStateStream: authStateStream ?? AuthService().authStateChanges,
      ),
    );
  }
}

/// Redirige dinámicamente entre [LobbyScreen] y [LoginScreen] según la sesión.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authStateStream,
  });

  final Stream<User?> authStateStream;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return StreamBuilder<User?>(
      stream: authStateStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: colorScheme.primary,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Error al verificar el estado de autenticación.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colorScheme.error),
                ),
              ),
            ),
          );
        }

        if (snapshot.hasData) {
          return const LobbyScreen();
        }

        return const LoginScreen();
      },
    );
  }
}
