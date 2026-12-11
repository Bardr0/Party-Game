import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/entrance_animations.dart';

/// Pantalla de juego: toca en cualquier parte para la siguiente carta,
/// calcada de la sección `isPlay` del HTML de referencia.
class PlayScreen extends StatelessWidget {
  const PlayScreen({
    super.key,
    required this.currentPackName,
    required this.currentCardText,
    required this.currentNames,
    required this.gameMode,
    required this.background,
    required this.breakButtonDisabled,
    required this.onNextCard,
    required this.onToggleBreakMode,
    required this.onEndGame,
  });

  final String? currentPackName;
  final String currentCardText;
  final List<String> currentNames;
  final GameMode gameMode;
  final Color background;
  final bool breakButtonDisabled;
  final VoidCallback onNextCard;
  final VoidCallback onToggleBreakMode;
  final VoidCallback onEndGame;

  @override
  Widget build(BuildContext context) {
    final isBreak = gameMode == GameMode.breakMode;

    return GestureDetector(
      onTap: onNextCard,
      behavior: HitTestBehavior.opaque,
      child: ColoredBox(
        color: background,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: onEndGame,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: PcgColors.cream,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                      ),
                      child: Text('Salir', style: PcgText.body(size: 13, weight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              // `LayoutBuilder` + `SingleChildScrollView` en vez de un
              // `Center` simple: con texto de carta muy largo o la fuente
              // del sistema agrandada (accesibilidad), el contenido podía
              // superar el alto disponible y desbordar sin forma de verlo
              // completo — acá, si entra, se centra igual que antes; si no
              // entra, se puede desplazar en vez de recortarse.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
                      child: Center(
                        child: PopIn(
                          duration: const Duration(milliseconds: 250),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 340),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 40),
                              decoration: BoxDecoration(
                                color: PcgColors.white,
                                border: Border.all(color: PcgColors.ink, width: pcgCardBorderW),
                                borderRadius: BorderRadius.circular(28),
                                boxShadow: [pcgHardShadow(dx: 8, dy: 8)],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (currentPackName != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: PcgColors.quaternary,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: PcgColors.ink, width: 2),
                                      ),
                                      child: Text(
                                        currentPackName!.toUpperCase(),
                                        style: PcgText.heading(size: 12, weight: FontWeight.w700),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (currentNames.isNotEmpty) ...[
                                    Text(
                                      currentNames.join('  →  '),
                                      textAlign: TextAlign.center,
                                      style: PcgText.heading(size: 20, color: PcgColors.primary),
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  Text(
                                    currentCardText,
                                    textAlign: TextAlign.center,
                                    style: PcgText.heading(size: 24, weight: FontWeight.w600).copyWith(height: 1.35),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Column(
                children: [
                  PillButton(
                    label: isBreak ? 'continuar' : 'break',
                    onPressed: breakButtonDisabled ? null : onToggleBreakMode,
                    background: isBreak ? PcgColors.secondary : PcgColors.primary,
                    fontSize: 18,
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Toca la pantalla para la siguiente carta',
                      style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.55)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
