import 'package:flutter/material.dart';

import '../models/game_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../widgets/auth_components.dart';
import 'game_screen.dart';

/// Pantalla principal de gestión de salas en tiempo real (Lobby).
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({
    super.key,
    this.authService,
    this.firestoreService,
  });

  final AuthService? authService;
  final FirestoreService? firestoreService;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _roomCodeController = TextEditingController();

  late final AuthService _authService;
  late final FirestoreService _firestoreService;
  late final Stream<List<GameModel>> _openGamesStream;

  bool _isSigningOut = false;
  bool _isCreatingGame = false;
  bool _isJoiningGame = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _firestoreService = widget.firestoreService ?? FirestoreService();
    _openGamesStream = _firestoreService.watchOpenGames();
  }

  @override
  void dispose() {
    _roomCodeController.dispose();
    super.dispose();
  }

  String get _playerName {
    final user = _authService.currentUser;
    final displayName = user?.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }
    return user?.email?.split('@').first ?? 'Jugador';
  }

  Future<void> _handleSignOut() async {
    setState(() => _isSigningOut = true);
    try {
      await _authService.signOut();
    } on AuthException catch (e) {
      _showMessage(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  Future<void> _handleCreateGame() async {
    final user = _authService.currentUser;
    if (user == null) {
      _showMessage('Debes iniciar sesión para crear una sala.', isError: true);
      return;
    }

    setState(() => _isCreatingGame = true);
    try {
      final game = await _firestoreService.createGame(
        uid: user.uid,
        playerName: _playerName,
      );
      if (mounted) {
        await _openGameScreen(game.id);
      }
    } on GameException catch (e) {
      _showMessage(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isCreatingGame = false);
      }
    }
  }

  Future<void> _handleJoinByCode([String? explicitCode]) async {
    FocusScope.of(context).unfocus();
    final user = _authService.currentUser;
    if (user == null) {
      _showMessage('Debes iniciar sesión para unirte a una sala.', isError: true);
      return;
    }

    final code = (explicitCode ?? _roomCodeController.text).trim().toUpperCase();
    if (code.length != 6) {
      _showMessage('Ingresa un código válido de 6 caracteres.', isError: true);
      return;
    }

    setState(() => _isJoiningGame = true);
    try {
      final joinedGame = await _firestoreService.joinGameByCode(
        roomCode: code,
        uid: user.uid,
        playerName: _playerName,
      );
      _roomCodeController.clear();
      if (mounted) {
        await _openGameScreen(joinedGame.id);
      }
    } on GameException catch (e) {
      _showMessage(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isJoiningGame = false);
      }
    }
  }

  Future<void> _openGameScreen(String gameId) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          gameId: gameId,
          authService: _authService,
          firestoreService: _firestoreService,
        ),
      ),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colorScheme.error : colorScheme.surface,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final user = _authService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('TIC TAC TOE • LOBBY'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: _isSigningOut ? null : _handleSignOut,
            icon: _isSigningOut
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.primary,
                    ),
                  )
                : Icon(
                    Icons.logout_rounded,
                    color: colorScheme.error,
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                _PlayerHeaderCard(
                  playerName: _playerName,
                  email: user?.email,
                  isCreatingGame: _isCreatingGame,
                  onCreateGame: _handleCreateGame,
                ),
                const SizedBox(height: 16),
                _JoinByCodeCard(
                  controller: _roomCodeController,
                  isJoining: _isJoiningGame,
                  onJoin: () => _handleJoinByCode(),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Icon(
                      Icons.podcasts_rounded,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Salas en tiempo real',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                StreamBuilder<List<GameModel>>(
                  stream: _openGamesStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: colorScheme.primary,
                          ),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return const AuthErrorBanner(
                        message:
                            'No se pudieron cargar las salas en tiempo real. Intenta nuevamente.',
                      );
                    }

                    final games = snapshot.data ?? const <GameModel>[];
                    if (games.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: colorScheme.onSurface.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.meeting_room_outlined,
                              size: 36,
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.45),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No hay salas abiertas por ahora',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Crea una nueva partida para invitar a otro jugador.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: games
                          .map(
                            (game) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _RoomCard(
                                game: game,
                                currentUid: user?.uid,
                                isBusy: _isJoiningGame,
                                onJoin: () => _handleJoinByCode(game.roomCode),
                              ),
                            ),
                          )
                          .toList(growable: false),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerHeaderCard extends StatelessWidget {
  const _PlayerHeaderCard({
    required this.playerName,
    required this.email,
    required this.isCreatingGame,
    required this.onCreateGame,
  });

  final String playerName;
  final String? email;
  final bool isCreatingGame;
  final VoidCallback onCreateGame;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const TicTacToeLogo(size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (email != null)
                      Text(
                        email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: isCreatingGame ? null : onCreateGame,
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: isCreatingGame
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.add_circle_outline_rounded),
              label: const Text(
                'Crear Partida',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JoinByCodeCard extends StatelessWidget {
  const _JoinByCodeCard({
    required this.controller,
    required this.isJoining,
    required this.onJoin,
  });

  final TextEditingController controller;
  final bool isJoining;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.secondary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Unirse con Código',
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !isJoining,
                  maxLength: 6,
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => onJoin(),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Ej. AB3X9K',
                    prefixIcon: Icon(
                      Icons.tag_rounded,
                      color: colorScheme.secondary,
                    ),
                    filled: true,
                    fillColor: const Color(0xFF0B0F19).withValues(alpha: 0.72),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colorScheme.onSurface.withValues(alpha: 0.14),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colorScheme.onSurface.withValues(alpha: 0.14),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colorScheme.secondary,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: isJoining ? null : onJoin,
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.secondary,
                    foregroundColor: colorScheme.onSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: isJoining
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onSecondary,
                          ),
                        )
                      : const Text(
                          'Unirse',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.game,
    required this.currentUid,
    required this.isBusy,
    required this.onJoin,
  });

  final GameModel game;
  final String? currentUid;
  final bool isBusy;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isWaiting = game.status == GameModel.statusWaiting;
    final isOwnRoom = currentUid != null && game.playerXId == currentUid;
    final canJoin = isWaiting && !isOwnRoom && !isBusy;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isWaiting ? colorScheme.primary : colorScheme.secondary)
              .withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0F19),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              game.roomCode,
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Creador: ${game.playerXName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isWaiting
                      ? (isOwnRoom ? 'Tu sala • Esperando rival' : 'Esperando rival')
                      : 'En curso (${game.playerOName ?? 'Rival'})',
                  style: textTheme.bodySmall?.copyWith(
                    color: isWaiting
                        ? colorScheme.primary
                        : colorScheme.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isWaiting)
            FilledButton.tonal(
              onPressed: canJoin ? onJoin : null,
              child: Text(isOwnRoom ? 'Tuya' : 'Unirse'),
            ),
        ],
      ),
    );
  }
}
