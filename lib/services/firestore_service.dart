import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/game_model.dart';

/// Excepción de dominio para operaciones sobre partidas en Cloud Firestore.
class GameException implements Exception {
  const GameException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Servicio encargado de la sincronización en tiempo real de partidas con Cloud Firestore.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String _roomCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final RegExp _roomCodeRegex = RegExp(r'^[A-Z0-9]{6}$');
  static final Random _random = Random.secure();

  CollectionReference<Map<String, dynamic>> get _gamesRef =>
      _firestore.collection('games');

  String _sanitizePlayerName(String rawName, String fallback) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return fallback;
    return trimmed.length > 20 ? trimmed.substring(0, 20) : trimmed;
  }

  String _generateRoomCode() {
    return List<String>.generate(
      6,
      (_) => _roomCodeAlphabet[_random.nextInt(_roomCodeAlphabet.length)],
    ).join();
  }

  /// Crea una nueva sala en Firestore asignando al creador como jugador `'X'`.
  Future<GameModel> createGame({
    required String uid,
    required String playerName,
  }) async {
    final cleanName = _sanitizePlayerName(playerName, 'Jugador X');
    final roomCode = await _generateUniqueRoomCode();
    final docRef = _gamesRef.doc();
    final now = DateTime.now();

    final payload = <String, dynamic>{
      'roomCode': roomCode,
      'playerXId': uid,
      'playerXName': cleanName,
      'playerOId': null,
      'playerOName': null,
      'board': List<String>.filled(9, ''),
      'currentTurn': 'X',
      'status': GameModel.statusWaiting,
      'winner': null,
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      await docRef.set(payload);
      return GameModel(
        id: docRef.id,
        roomCode: roomCode,
        playerXId: uid,
        playerXName: cleanName,
        createdAt: now,
      );
    } on FirebaseException {
      throw const GameException(
        'No se pudo crear la sala. Verifica tu conexión e inténtalo de nuevo.',
      );
    }
  }

  Future<String> _generateUniqueRoomCode() async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final candidate = _generateRoomCode();
      final existing = await _gamesRef
          .where('roomCode', isEqualTo: candidate)
          .where('status', whereIn: [
            GameModel.statusWaiting,
            GameModel.statusPlaying,
          ])
          .limit(1)
          .get();
      if (existing.docs.isEmpty) {
        return candidate;
      }
    }
    return _generateRoomCode();
  }

  /// Busca una sala disponible por su código de 6 caracteres y une al jugador `'O'`
  /// de manera atómica mediante una transacción.
  Future<GameModel> joinGameByCode({
    required String roomCode,
    required String uid,
    required String playerName,
  }) async {
    final normalizedCode = roomCode.trim().toUpperCase();
    if (!_roomCodeRegex.hasMatch(normalizedCode)) {
      throw const GameException(
        'El código de sala debe tener 6 caracteres alfanuméricos.',
      );
    }

    final cleanName = _sanitizePlayerName(playerName, 'Jugador O');

    try {
      final query = await _gamesRef
          .where('roomCode', isEqualTo: normalizedCode)
          .limit(5)
          .get();

      if (query.docs.isEmpty) {
        throw const GameException('No se encontró ninguna sala con ese código.');
      }

      DocumentSnapshot<Map<String, dynamic>>? targetDoc;
      for (final doc in query.docs) {
        if (doc.data()['status'] == GameModel.statusWaiting) {
          targetDoc = doc;
          break;
        }
      }

      if (targetDoc == null) {
        throw const GameException('La sala ya está llena o ha finalizado.');
      }

      final docRef = targetDoc.reference;

      return await _firestore.runTransaction<GameModel>((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw const GameException('La sala ya no existe.');
        }

        final game = GameModel.fromFirestore(snapshot);
        if (game.status != GameModel.statusWaiting || game.playerOId != null) {
          throw const GameException('La sala ya no está disponible.');
        }
        if (game.playerXId == uid) {
          throw const GameException('No puedes unirte a tu propia partida.');
        }

        transaction.update(docRef, <String, dynamic>{
          'playerOId': uid,
          'playerOName': cleanName,
          'status': GameModel.statusPlaying,
        });

        return game.copyWith(
          playerOId: uid,
          playerOName: cleanName,
          status: GameModel.statusPlaying,
        );
      });
    } on GameException {
      rethrow;
    } on FirebaseException {
      throw const GameException(
        'No se pudo unir a la sala. Inténtalo nuevamente.',
      );
    }
  }

  /// Devuelve un stream en tiempo real de las salas en espera o en juego,
  /// ordenadas en memoria por fecha de creación descendente.
  Stream<List<GameModel>> watchOpenGames() {
    return _gamesRef
        .where(
          'status',
          whereIn: [GameModel.statusWaiting, GameModel.statusPlaying],
        )
        .snapshots()
        .map((snapshot) {
      final games = snapshot.docs.map(GameModel.fromFirestore).toList();
      games.sort((a, b) {
        final aTime = a.createdAt;
        final bTime = b.createdAt;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return -1;
        if (bTime == null) return 1;
        return bTime.compareTo(aTime);
      });
      return List<GameModel>.unmodifiable(games);
    });
  }

  /// Devuelve un stream en tiempo real de una partida específica.
  Stream<GameModel?> watchGame(String gameId) {
    return _gamesRef.doc(gameId).snapshots().map(
          (doc) => doc.exists ? GameModel.fromFirestore(doc) : null,
        );
  }

  /// Ejecuta un movimiento atómico validando turno, casilla libre y estado de victoria/empate.
  Future<void> makeMove({
    required String gameId,
    required int index,
    required String uid,
  }) async {
    if (index < 0 || index >= 9) {
      throw const GameException('Posición de tablero inválida.');
    }

    final docRef = _gamesRef.doc(gameId);

    try {
      await _firestore.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw const GameException('La partida ya no existe.');
        }

        final game = GameModel.fromFirestore(snapshot);
        if (game.status != GameModel.statusPlaying) {
          throw const GameException('La partida no está en curso.');
        }

        final String playerSymbol;
        if (uid == game.playerXId) {
          playerSymbol = 'X';
        } else if (uid == game.playerOId) {
          playerSymbol = 'O';
        } else {
          throw const GameException('No perteneces a esta partida.');
        }

        if (game.currentTurn != playerSymbol) {
          throw const GameException('Aún no es tu turno.');
        }

        if (game.board[index].isNotEmpty) {
          throw const GameException('Esa casilla ya está ocupada.');
        }

        final updatedBoard = List<String>.from(game.board);
        updatedBoard[index] = playerSymbol;

        final winner = GameModel.evaluateWinner(updatedBoard);
        final nextStatus =
            winner != null ? GameModel.statusFinished : GameModel.statusPlaying;
        final nextTurn = playerSymbol == 'X' ? 'O' : 'X';

        transaction.update(docRef, <String, dynamic>{
          'board': updatedBoard,
          'currentTurn': winner != null ? game.currentTurn : nextTurn,
          'status': nextStatus,
          'winner': winner,
        });
      });
    } on GameException {
      rethrow;
    } on FirebaseException {
      throw const GameException(
        'No se pudo registrar la jugada. Inténtalo de nuevo.',
      );
    }
  }

  /// Reinicia el tablero de una sala de forma atómica para jugar una revancha.
  Future<void> resetGame(String gameId) async {
    final docRef = _gamesRef.doc(gameId);

    try {
      await _firestore.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw const GameException('La partida ya no existe.');
        }

        final game = GameModel.fromFirestore(snapshot);
        final hasBothPlayers = game.playerXId.isNotEmpty &&
            game.playerOId != null &&
            game.playerOId!.isNotEmpty;

        if (!hasBothPlayers) {
          throw const GameException(
            'El rival abandonó la sala. No es posible jugar revancha.',
          );
        }

        transaction.update(docRef, <String, dynamic>{
          'board': List<String>.filled(9, ''),
          'currentTurn': 'X',
          'status': GameModel.statusPlaying,
          'winner': null,
        });
      });
    } on GameException {
      rethrow;
    } on FirebaseException {
      throw const GameException(
        'No se pudo reiniciar la partida. Inténtalo de nuevo.',
      );
    }
  }

  /// Gestiona de forma atómica el abandono de una sala por parte de un jugador.
  Future<void> leaveGame({
    required String gameId,
    required String uid,
  }) async {
    final docRef = _gamesRef.doc(gameId);

    try {
      await _firestore.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) return;

        final game = GameModel.fromFirestore(snapshot);
        final isPlayerX = uid == game.playerXId;
        final isPlayerO = uid == game.playerOId;
        if (!isPlayerX && !isPlayerO) return;

        if (isPlayerX || game.playerXId.isEmpty) {
          transaction.delete(docRef);
          return;
        }

        final updates = <String, dynamic>{
          'playerOId': null,
          'playerOName': null,
        };

        if (game.status == GameModel.statusPlaying) {
          updates['status'] = GameModel.statusFinished;
          updates['winner'] = 'X';
        }

        transaction.update(docRef, updates);
      });
    } on FirebaseException {
      throw const GameException(
        'No se pudo abandonar la sala. Inténtalo de nuevo.',
      );
    }
  }
}
