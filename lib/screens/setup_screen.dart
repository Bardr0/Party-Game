import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// "Iniciar partida": resumen de colecciones marcadas y botón de arranque,
/// calcado de la sección `isSetup` del HTML de referencia.
class SetupScreen extends StatelessWidget {
  const SetupScreen({
    super.key,
    required this.packs,
    required this.playerCount,
    required this.onBack,
    required this.onStart,
  });

  final List<CollectionPack> packs;
  final int playerCount;
  final VoidCallback onBack;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final setupPacks = packs
        .where((p) => p.selected && !p.breakSelected && p.cards.where((c) => c.active).isNotEmpty)
        .toList();
    final totalCards = setupPacks.fold<int>(0, (sum, p) => sum + p.cards.where((c) => c.active).length);
    final disabled = totalCards == 0 || playerCount < 2;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              RoundIconButton(icon: '←', onPressed: onBack),
              const SizedBox(width: 12),
              Text('Iniciar partida', style: PcgText.heading(size: 24)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              Text(
                'Colecciones marcadas para este modo:',
                style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.6)),
              ),
              const SizedBox(height: 16),
              for (final pack in setupPacks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: PcgColors.white,
                      border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            pack.name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PcgText.body(size: 15, weight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${pack.cards.where((c) => c.active).length} cartas',
                          style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  ),
                ),
              if (setupPacks.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No hay colecciones marcadas para este modo. Ve a Colecciones y marca alguna.',
                    textAlign: TextAlign.center,
                    style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.55)),
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                '$totalCards cartas listas · $playerCount jugadores',
                textAlign: TextAlign.center,
                style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 16),
              PillButton(label: '¡EMPEZAR!', onPressed: disabled ? null : onStart),
            ],
          ),
        ),
      ],
    );
  }
}
