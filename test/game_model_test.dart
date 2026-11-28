import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finalproject/models/game_model.dart';

void main() {
  group('GameModel serialización', () {
    test('inicializa valores por defecto correctamente', () {
      final game = GameModel(
        id: 'game-1',
        roomCode: 'AB12CD',
        playerXId: 'uid-x',
        playerXName: 'Alex',
      );

      expect(game.board.length, 9);
      expect(game.board.every((cell) => cell.isEmpty), isTrue);
      expect(game.currentTurn, 'X');
      expect(game.status, GameModel.statusWaiting);
      expect(game.winner, isNull);
    });

    test('toMap y fromMap preservan todos los campos', () {
      final now = DateTime(2026, 11, 27, 23, 0);
      final original = GameModel(
        id: 'game-42',
        roomCode: 'XYZ789',
        playerXId: 'uid-1',
        playerXName: 'Player One',
        playerOId: 'uid-2',
        playerOName: 'Player Two',
        board: const ['X', 'O', '', 'X', '', '', '', '', ''],
        currentTurn: 'O',
        status: GameModel.statusPlaying,
        winner: null,
        createdAt: now,
      );

      final map = original.toMap();
      expect(map['roomCode'], 'XYZ789');
      expect(map['createdAt'], isA<Timestamp>());

      final restored = GameModel.fromMap(map, id: 'game-42');
      expect(restored.id, 'game-42');
      expect(restored.roomCode, 'XYZ789');
      expect(restored.playerXId, 'uid-1');
      expect(restored.playerXName, 'Player One');
      expect(restored.playerOId, 'uid-2');
      expect(restored.playerOName, 'Player Two');
      expect(restored.board, ['X', 'O', '', 'X', '', '', '', '', '']);
      expect(restored.currentTurn, 'O');
      expect(restored.status, GameModel.statusPlaying);
      expect(restored.winner, isNull);
      expect(restored.createdAt, now);
    });
  });

  group('GameModel.evaluateWinner', () {
    test('detecta victoria horizontal', () {
      expect(
        GameModel.evaluateWinner(['X', 'X', 'X', 'O', 'O', '', '', '', '']),
        'X',
      );
      expect(
        GameModel.evaluateWinner(['', '', '', 'O', 'O', 'O', 'X', 'X', '']),
        'O',
      );
    });

    test('detecta victoria vertical', () {
      expect(
        GameModel.evaluateWinner(['X', 'O', '', 'X', 'O', '', 'X', '', '']),
        'X',
      );
      expect(
        GameModel.evaluateWinner(['X', '', 'O', 'X', '', 'O', '', 'X', 'O']),
        'O',
      );
    });

    test('detecta victoria diagonal', () {
      expect(
        GameModel.evaluateWinner(['X', 'O', '', '', 'X', 'O', '', '', 'X']),
        'X',
      );
      expect(
        GameModel.evaluateWinner(['X', '', 'O', '', 'O', 'X', 'O', '', '']),
        'O',
      );
    });

    test('detecta empate cuando el tablero está lleno sin ganador', () {
      expect(
        GameModel.evaluateWinner(['X', 'O', 'X', 'X', 'O', 'O', 'O', 'X', 'X']),
        GameModel.resultDraw,
      );
    });

    test('retorna null cuando la partida sigue en curso', () {
      expect(
        GameModel.evaluateWinner(['X', 'O', '', '', 'X', '', '', '', '']),
        isNull,
      );
    });
  });
}
