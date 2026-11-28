import 'package:flutter/material.dart';

import '../models/game_model.dart';

/// Tarjeta de marcador para cada jugador ('X' o 'O') con resaltado de turno activo.
class PlayerScoreCard extends StatelessWidget {
  const PlayerScoreCard({
    super.key,
    required this.symbol,
    required this.playerName,
    required this.isActiveTurn,
    required this.isCurrentUser,
  });

  final String symbol;
  final String? playerName;
  final bool isActiveTurn;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accentColor =
        symbol == 'X' ? colorScheme.primary : colorScheme.secondary;
    final displayName =
        (playerName != null && playerName!.trim().isNotEmpty)
            ? playerName!
            : 'Esperando...';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isActiveTurn
              ? accentColor
              : colorScheme.onSurface.withValues(alpha: 0.12),
          width: isActiveTurn ? 1.8 : 1.0,
        ),
        boxShadow: isActiveTurn
            ? [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  symbol,
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              const Spacer(),
              if (isCurrentUser)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Tú',
                    style: textTheme.labelSmall?.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: playerName == null
                  ? colorScheme.onSurface.withValues(alpha: 0.45)
                  : colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isActiveTurn ? 'Turno activo' : 'Jugador $symbol',
            style: textTheme.labelSmall?.copyWith(
              color: isActiveTurn
                  ? accentColor
                  : colorScheme.onSurface.withValues(alpha: 0.55),
              fontWeight: isActiveTurn ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner que muestra el estado actual de la partida.
class GameStatusBanner extends StatelessWidget {
  const GameStatusBanner({
    super.key,
    required this.game,
    required this.currentUid,
  });

  final GameModel game;
  final String? currentUid;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final String? mySymbol = currentUid == game.playerXId
        ? 'X'
        : (currentUid == game.playerOId ? 'O' : null);

    late final String label;
    late final Color accentColor;
    late final IconData icon;

    if (game.status == GameModel.statusWaiting) {
      label = 'Esperando rival...';
      accentColor = colorScheme.primary;
      icon = Icons.hourglass_top_rounded;
    } else if (game.status == GameModel.statusFinished) {
      if (game.winner == GameModel.resultDraw) {
        label = 'Empate';
        accentColor = colorScheme.secondary;
        icon = Icons.handshake_rounded;
      } else if (mySymbol != null && game.winner == mySymbol) {
        label = '¡Ganaste!';
        accentColor = colorScheme.primary;
        icon = Icons.emoji_events_rounded;
      } else {
        label = 'Has perdido';
        accentColor = colorScheme.error;
        icon = Icons.sentiment_dissatisfied_rounded;
      }
    } else {
      final isMyTurn = mySymbol != null && game.currentTurn == mySymbol;
      if (isMyTurn) {
        label = 'Tu turno';
        accentColor =
            mySymbol == 'X' ? colorScheme.primary : colorScheme.secondary;
        icon = Icons.touch_app_rounded;
      } else {
        label = 'Turno del rival';
        accentColor = colorScheme.onSurface.withValues(alpha: 0.72);
        icon = Icons.schedule_rounded;
      }
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: accentColor),
          const SizedBox(width: 10),
          Text(
            label,
            style: textTheme.titleSmall?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tablero 3x3 interactivo con animaciones al marcar 'X' u 'O'.
class TicTacToeBoard extends StatelessWidget {
  const TicTacToeBoard({
    super.key,
    required this.board,
    required this.canInteract,
    required this.onCellTap,
  });

  final List<String> board;
  final bool canInteract;
  final ValueChanged<int> onCellTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: colorScheme.onSurface.withValues(alpha: 0.12),
          ),
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 9,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final value = board[index];
            final isCellAvailable = canInteract && value.isEmpty;

            return _BoardCell(
              key: ValueKey<String>('board-cell-$index'),
              value: value,
              enabled: isCellAvailable,
              onTap: isCellAvailable ? () => onCellTap(index) : null,
            );
          },
        ),
      ),
    );
  }
}

class _BoardCell extends StatelessWidget {
  const _BoardCell({
    super.key,
    required this.value,
    required this.enabled,
    required this.onTap,
  });

  final String value;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final symbolColor = value == 'X'
        ? colorScheme.primary
        : (value == 'O' ? colorScheme.secondary : Colors.transparent);

    return Material(
      color: const Color(0xFF0B0F19),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: colorScheme.primary.withValues(alpha: 0.18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: value.isNotEmpty
                  ? symbolColor.withValues(alpha: 0.45)
                  : (enabled
                      ? colorScheme.onSurface.withValues(alpha: 0.18)
                      : colorScheme.onSurface.withValues(alpha: 0.08)),
              width: value.isNotEmpty ? 1.6 : 1.0,
            ),
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutBack,
                ),
                child: child,
              ),
              child: value.isEmpty
                  ? const SizedBox.shrink(key: ValueKey<String>('empty'))
                  : Text(
                      value,
                      key: ValueKey<String>('symbol-$value'),
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        color: symbolColor,
                        height: 1,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
