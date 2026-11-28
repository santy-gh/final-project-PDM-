import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo de datos que representa una partida de Tic Tac Toe en Cloud Firestore.
class GameModel {
  GameModel({
    required this.id,
    required this.roomCode,
    required this.playerXId,
    required this.playerXName,
    this.playerOId,
    this.playerOName,
    List<String>? board,
    this.currentTurn = 'X',
    this.status = statusWaiting,
    this.winner,
    this.createdAt,
  }) : board = List<String>.unmodifiable(
          board != null && board.length == 9
              ? board
              : List<String>.filled(9, ''),
        );

  static const String statusWaiting = 'waiting';
  static const String statusPlaying = 'playing';
  static const String statusFinished = 'finished';
  static const String resultDraw = 'draw';

  final String id;
  final String roomCode;
  final String playerXId;
  final String playerXName;
  final String? playerOId;
  final String? playerOName;
  final List<String> board;
  final String currentTurn;
  final String status;
  final String? winner;
  final DateTime? createdAt;

  /// Serializa la instancia a un mapa compatible con Cloud Firestore.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'roomCode': roomCode,
      'playerXId': playerXId,
      'playerXName': playerXName,
      'playerOId': playerOId,
      'playerOName': playerOName,
      'board': List<String>.from(board),
      'currentTurn': currentTurn,
      'status': status,
      'winner': winner,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
    };
  }

  /// Construye un [GameModel] desde un mapa y su identificador de documento.
  factory GameModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    final rawBoard = map['board'];
    final parsedBoard = rawBoard is Iterable
        ? rawBoard.map((item) => item.toString()).toList()
        : List<String>.filled(9, '');

    final rawCreatedAt = map['createdAt'];
    DateTime? parsedCreatedAt;
    if (rawCreatedAt is Timestamp) {
      parsedCreatedAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is DateTime) {
      parsedCreatedAt = rawCreatedAt;
    }

    return GameModel(
      id: id,
      roomCode: (map['roomCode'] as String? ?? '').toUpperCase(),
      playerXId: map['playerXId'] as String? ?? '',
      playerXName: map['playerXName'] as String? ?? 'Jugador X',
      playerOId: map['playerOId'] as String?,
      playerOName: map['playerOName'] as String?,
      board: parsedBoard.length == 9 ? parsedBoard : List<String>.filled(9, ''),
      currentTurn: map['currentTurn'] as String? ?? 'X',
      status: map['status'] as String? ?? statusWaiting,
      winner: map['winner'] as String?,
      createdAt: parsedCreatedAt,
    );
  }

  /// Construye un [GameModel] a partir de un [DocumentSnapshot] de Firestore.
  factory GameModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return GameModel.fromMap(data, id: doc.id);
  }

  GameModel copyWith({
    String? id,
    String? roomCode,
    String? playerXId,
    String? playerXName,
    String? playerOId,
    String? playerOName,
    List<String>? board,
    String? currentTurn,
    String? status,
    String? winner,
    DateTime? createdAt,
  }) {
    return GameModel(
      id: id ?? this.id,
      roomCode: roomCode ?? this.roomCode,
      playerXId: playerXId ?? this.playerXId,
      playerXName: playerXName ?? this.playerXName,
      playerOId: playerOId ?? this.playerOId,
      playerOName: playerOName ?? this.playerOName,
      board: board ?? this.board,
      currentTurn: currentTurn ?? this.currentTurn,
      status: status ?? this.status,
      winner: winner ?? this.winner,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Evalúa el tablero de 9 casillas y devuelve:
  /// - `'X'` o `'O'` si hay un ganador,
  /// - `'draw'` si todas las casillas están ocupadas sin ganador,
  /// - `null` si la partida continúa en curso.
  static String? evaluateWinner(List<String> board) {
    if (board.length != 9) {
      throw ArgumentError('El tablero debe contener exactamente 9 casillas.');
    }

    const winningLines = <List<int>>[
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ];

    for (final line in winningLines) {
      final a = board[line[0]];
      final b = board[line[1]];
      final c = board[line[2]];

      if (a.isNotEmpty && a == b && a == c) {
        return a;
      }
    }

    if (!board.contains('')) {
      return resultDraw;
    }

    return null;
  }
}
