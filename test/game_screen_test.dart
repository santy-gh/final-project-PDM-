import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finalproject/models/game_model.dart';
import 'package:finalproject/screens/game_screen.dart';
import 'package:finalproject/services/auth_service.dart';
import 'package:finalproject/services/firestore_service.dart';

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

class _FakeFirestoreService implements FirestoreService {
  _FakeFirestoreService(this.controller);

  final StreamController<GameModel?> controller;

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
  Stream<GameModel?> watchGame(String gameId) => controller.stream;

  @override
  Stream<List<GameModel>> watchOpenGames() =>
      const Stream<List<GameModel>>.empty();
}

void main() {
  testWidgets(
      'GameScreen renderiza 9 casillas y actualiza estados de espera, turno y resultado',
      (WidgetTester tester) async {
    final controller = StreamController<GameModel?>();
    addTearDown(controller.close);

    final fakeAuth = _FakeAuthService();
    final fakeFirestore = _FakeFirestoreService(controller);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          gameId: 'game-1',
          authService: fakeAuth,
          firestoreService: fakeFirestore,
          currentUserId: 'uid-x',
        ),
      ),
    );

    // Estado esperando rival
    controller.add(
      GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        status: GameModel.statusWaiting,
      ),
    );
    await tester.pump();

    expect(find.text('SALA AB12CD'), findsOneWidget);
    expect(find.text('Esperando rival...'), findsOneWidget);
    for (var i = 0; i < 9; i++) {
      expect(find.byKey(ValueKey<String>('board-cell-$i')), findsOneWidget);
    }

    // Turno del usuario actual ('X')
    controller.add(
      GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        playerOId: 'uid-o',
        playerOName: 'Sam',
        currentTurn: 'X',
        status: GameModel.statusPlaying,
      ),
    );
    await tester.pump();

    expect(find.text('Tu turno'), findsOneWidget);

    // Turno del rival ('O')
    controller.add(
      GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        playerOId: 'uid-o',
        playerOName: 'Sam',
        board: const ['X', '', '', '', '', '', '', '', ''],
        currentTurn: 'O',
        status: GameModel.statusPlaying,
      ),
    );
    await tester.pump();

    expect(find.text('Turno del rival'), findsOneWidget);

    // Victoria de 'X'
    controller.add(
      GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        playerOId: 'uid-o',
        playerOName: 'Sam',
        board: const ['X', 'X', 'X', 'O', 'O', '', '', '', ''],
        currentTurn: 'X',
        status: GameModel.statusFinished,
        winner: 'X',
      ),
    );
    await tester.pump();

    expect(find.text('¡Ganaste!'), findsOneWidget);
    expect(find.text('Jugar Revancha'), findsOneWidget);
    expect(find.text('Volver al Lobby'), findsOneWidget);

    // Derrota de 'X' (gana 'O')
    controller.add(
      GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        playerOId: 'uid-o',
        playerOName: 'Sam',
        board: const ['X', 'X', '', 'O', 'O', 'O', 'X', '', ''],
        currentTurn: 'O',
        status: GameModel.statusFinished,
        winner: 'O',
      ),
    );
    await tester.pump();

    expect(find.text('Has perdido'), findsOneWidget);

    // Empate
    controller.add(
      GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        playerOId: 'uid-o',
        playerOName: 'Sam',
        board: const ['X', 'O', 'X', 'X', 'O', 'O', 'O', 'X', 'X'],
        currentTurn: 'X',
        status: GameModel.statusFinished,
        winner: GameModel.resultDraw,
      ),
    );
    await tester.pump();

    expect(find.text('Empate'), findsOneWidget);
  });

  testWidgets(
      'GameScreen oculta revancha y muestra aviso cuando el rival abandona la sala',
      (WidgetTester tester) async {
    final controller = StreamController<GameModel?>();
    addTearDown(controller.close);

    final fakeAuth = _FakeAuthService();
    final fakeFirestore = _FakeFirestoreService(controller);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          gameId: 'game-2',
          authService: fakeAuth,
          firestoreService: fakeFirestore,
          currentUserId: 'uid-x',
        ),
      ),
    );

    controller.add(
      GameModel(
        id: 'game-2',
        roomCode: 'ZZ99AA',
        playerXId: 'uid-x',
        playerXName: 'Alex',
        playerOId: null,
        playerOName: null,
        board: const ['X', 'O', '', '', 'X', '', '', '', ''],
        currentTurn: 'X',
        status: GameModel.statusFinished,
        winner: 'X',
      ),
    );
    await tester.pump();

    expect(find.text('El rival abandonó la sala'), findsOneWidget);
    expect(find.text('Jugar Revancha'), findsNothing);
    expect(find.text('Volver al Lobby'), findsOneWidget);
  });
}
