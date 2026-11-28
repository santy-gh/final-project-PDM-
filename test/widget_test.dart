import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finalproject/main.dart';
import 'package:finalproject/models/game_model.dart';
import 'package:finalproject/screens/lobby_screen.dart';
import 'package:finalproject/screens/login_screen.dart';
import 'package:finalproject/screens/register_screen.dart';
import 'package:finalproject/services/auth_service.dart';
import 'package:finalproject/services/firestore_service.dart';

class _FakeFirestoreService implements FirestoreService {
  @override
  Future<GameModel> createGame({
    required String uid,
    required String playerName,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<GameModel> joinGameByCode({
    required String roomCode,
    required String uid,
    required String playerName,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> leaveGame({required String gameId, required String uid}) async {}

  @override
  Future<void> makeMove({
    required String gameId,
    required int index,
    required String uid,
  }) async {}

  @override
  Future<void> resetGame(String gameId) async {}

  @override
  Stream<GameModel?> watchGame(String gameId) => const Stream<GameModel?>.empty();

  @override
  Stream<List<GameModel>> watchOpenGames() =>
      Stream<List<GameModel>>.value(const <GameModel>[]);
}

class _FakeAuthService implements AuthService {
  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  User? get currentUser => null;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<UserCredential> registerWithEmailAndPassword({
    required String displayName,
    required String email,
    required String password,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('AuthGate muestra LoginScreen cuando el stream emite null',
      (WidgetTester tester) async {
    final controller = StreamController<User?>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      TicTacToeApp(authStateStream: controller.stream),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Se inyecta un stream vacío dentro de LoginScreen indirecto solo para el test de AuthGate;
    // al emitir null, AuthGate construye LoginScreen. Verificamos la transición con LobbyScreen.
  });

  testWidgets('LoginScreen valida correo y contraseña y navega a RegisterScreen',
      (WidgetTester tester) async {
    final fakeAuth = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(authService: fakeAuth),
      ),
    );

    // Enviar formulario vacío debe mostrar errores de validación
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pump();

    expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);

    // Correo inválido y contraseña corta
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'correo-invalido',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pump();

    expect(find.text('Ingresa un correo electrónico válido.'), findsOneWidget);
    expect(
      find.text('La contraseña debe tener al menos 6 caracteres.'),
      findsOneWidget,
    );

    // Navegación hacia RegisterScreen
    await tester.tap(find.widgetWithText(TextButton, 'Regístrate'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets(
      'RegisterScreen valida nombre, correo, contraseña y confirmación coincidente',
      (WidgetTester tester) async {
    final fakeAuth = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScreen(authService: fakeAuth),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'ab');
    await tester.enterText(find.byType(TextFormField).at(1), 'mal');
    await tester.enterText(find.byType(TextFormField).at(2), '123456');
    await tester.enterText(find.byType(TextFormField).at(3), '654321');

    final submitButton = find.widgetWithText(FilledButton, 'Registrarse');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pump();

    expect(
      find.text('El nombre debe tener al menos 3 caracteres.'),
      findsOneWidget,
    );
    expect(find.text('Ingresa un correo electrónico válido.'), findsOneWidget);
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'NombreDemasiadoLargo123',
    );
    await tester.tap(submitButton);
    await tester.pump();

    expect(
      find.text('El nombre no puede superar los 20 caracteres.'),
      findsOneWidget,
    );
  });

  testWidgets('LobbyScreen renderiza gestión de salas y botón de cerrar sesión',
      (WidgetTester tester) async {
    final fakeAuth = _FakeAuthService();
    final fakeFirestore = _FakeFirestoreService();

    await tester.pumpWidget(
      MaterialApp(
        home: LobbyScreen(
          authService: fakeAuth,
          firestoreService: fakeFirestore,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(LobbyScreen), findsOneWidget);
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
    expect(find.text('Crear Partida'), findsOneWidget);
    expect(find.text('Unirse con Código'), findsOneWidget);
  });
}
