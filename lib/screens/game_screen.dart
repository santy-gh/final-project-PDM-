import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/game_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../widgets/auth_components.dart';
import '../widgets/game_board_widgets.dart';

/// Pantalla principal de la partida de Tic Tac Toe sincronizada en tiempo real.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.gameId,
    this.authService,
    this.firestoreService,
    this.currentUserId,
  });

  final String gameId;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  /// Permite inyectar el UID en pruebas de widgets sin inicializar Firebase Auth.
  final String? currentUserId;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final AuthService _authService;
  late final FirestoreService _firestoreService;
  late final Stream<GameModel?> _gameStream;

  bool _isProcessingMove = false;
  bool _isResetting = false;
  bool _isLeaving = false;
  bool _handledMissingGame = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _firestoreService = widget.firestoreService ?? FirestoreService();
    _gameStream = _firestoreService.watchGame(widget.gameId);
  }

  String? get _currentUid =>
      widget.currentUserId ?? _authService.currentUser?.uid;

  Future<void> _handleCellTap(int index) async {
    final uid = _currentUid;
    if (uid == null || _isProcessingMove) return;

    setState(() => _isProcessingMove = true);
    try {
      await _firestoreService.makeMove(
        gameId: widget.gameId,
        index: index,
        uid: uid,
      );
    } on GameException catch (e) {
      _showMessage(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isProcessingMove = false);
      }
    }
  }

  Future<void> _handleResetGame() async {
    if (_isResetting) return;
    setState(() => _isResetting = true);
    try {
      await _firestoreService.resetGame(widget.gameId);
    } on GameException catch (e) {
      _showMessage(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isResetting = false);
      }
    }
  }

  Future<void> _handleLeaveGame() async {
    if (_isLeaving) return;
    setState(() => _isLeaving = true);

    final uid = _currentUid;
    try {
      if (uid != null) {
        await _firestoreService.leaveGame(
          gameId: widget.gameId,
          uid: uid,
        );
      }
    } on GameException catch (e) {
      _showMessage(e.message, isError: true);
    } finally {
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _copyRoomCode(String roomCode) async {
    await Clipboard.setData(ClipboardData(text: roomCode));
    _showMessage('Código $roomCode copiado al portapapeles.');
  }

  void _handleMissingGameOnce() {
    if (_handledMissingGame) return;
    _handledMissingGame = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showMessage('La sala fue cerrada o ya no existe.', isError: true);
      Navigator.of(context).maybePop();
    });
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
    final uid = _currentUid;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleLeaveGame();
      },
      child: StreamBuilder<GameModel?>(
        stream: _gameStream,
        builder: (context, snapshot) {
          final game = snapshot.data;

          if (snapshot.connectionState != ConnectionState.waiting &&
              !snapshot.hasError &&
              game == null) {
            _handleMissingGameOnce();
            return Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: colorScheme.primary),
              ),
            );
          }

          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Salir de la sala',
                onPressed: _isLeaving ? null : _handleLeaveGame,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              title: game == null
                  ? const Text('Cargando sala...')
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'SALA ${game.roomCode}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Copiar código',
                          onPressed: () => _copyRoomCode(game.roomCode),
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
              actions: [
                IconButton(
                  tooltip: 'Abandonar partida',
                  onPressed: _isLeaving ? null : _handleLeaveGame,
                  icon: Icon(
                    Icons.exit_to_app_rounded,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: _buildBody(context, snapshot, uid),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<GameModel?> snapshot,
    String? uid,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    if (snapshot.connectionState == ConnectionState.waiting) {
      return Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    }

    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AuthErrorBanner(
                message: 'No se pudo sincronizar la partida en tiempo real.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _handleLeaveGame,
                child: const Text('Volver al Lobby'),
              ),
            ],
          ),
        ),
      );
    }

    final game = snapshot.data;
    if (game == null) {
      return Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    }

    final String? mySymbol =
        uid == game.playerXId ? 'X' : (uid == game.playerOId ? 'O' : null);
    final hasBothPlayers = game.playerXId.isNotEmpty &&
        game.playerOId != null &&
        game.playerOId!.isNotEmpty;
    final isPlaying = game.status == GameModel.statusPlaying;
    final isMyTurn =
        isPlaying && mySymbol != null && game.currentTurn == mySymbol;
    final canInteract = isMyTurn && !_isProcessingMove && !_isLeaving;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PlayerScoreCard(
                      symbol: 'X',
                      playerName: game.playerXName,
                      isActiveTurn: isPlaying && game.currentTurn == 'X',
                      isCurrentUser: uid != null && uid == game.playerXId,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PlayerScoreCard(
                      symbol: 'O',
                      playerName: game.playerOName,
                      isActiveTurn: isPlaying && game.currentTurn == 'O',
                      isCurrentUser: uid != null && uid == game.playerOId,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GameStatusBanner(game: game, currentUid: uid),
              const SizedBox(height: 20),
              TicTacToeBoard(
                board: game.board,
                canInteract: canInteract,
                onCellTap: _handleCellTap,
              ),
              if (game.status == GameModel.statusFinished) ...[
                const SizedBox(height: 22),
                if (!hasBothPlayers) ...[
                  const AuthErrorBanner(
                    message: 'El rival abandonó la sala',
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _isLeaving ? null : _handleLeaveGame,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.onSurface,
                        side: BorderSide(
                          color: colorScheme.onSurface.withValues(alpha: 0.25),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.home_outlined),
                      label: const Text(
                        'Volver al Lobby',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: _isResetting ? null : _handleResetGame,
                            style: FilledButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              foregroundColor: colorScheme.onPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: _isResetting
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.onPrimary,
                                    ),
                                  )
                                : const Icon(Icons.replay_rounded),
                            label: const Text(
                              'Jugar Revancha',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: _isLeaving ? null : _handleLeaveGame,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.onSurface,
                              side: BorderSide(
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.25),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.home_outlined),
                            label: const Text(
                              'Volver al Lobby',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
