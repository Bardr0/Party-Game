import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Detalle de una colección: lista de cartas con toggle activa/inactiva y
/// borrado, calcado de la sección `isPackDetail` del HTML de referencia.
class PackDetailScreen extends StatelessWidget {
  const PackDetailScreen({
    super.key,
    required this.pack,
    required this.onBack,
    required this.onToggleCard,
    required this.onDeleteCard,
    required this.onAddCard,
  });

  final CollectionPack pack;
  final VoidCallback onBack;
  final ValueChanged<String> onToggleCard;
  final ValueChanged<String> onDeleteCard;
  final VoidCallback onAddCard;

  Future<void> _confirmDelete(BuildContext context, PackCard card) async {
    final hasLinkedCard =
        card.isRuleCancellation || pack.cards.any((c) => c.cancelsCardId == card.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar carta'),
        content: Text(
          hasLinkedCard
              ? '¿Borrar esta carta? También se borrará la carta ligada (la regla o su anulación).'
              : '¿Borrar esta carta?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed == true) onDeleteCard(card.id);
  }

  @override
  Widget build(BuildContext context) {
    final canAddCards = !pack.isDefault;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              RoundIconButton(icon: '←', onPressed: onBack),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  pack.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PcgText.heading(size: 22),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              for (final card in pack.cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Opacity(
                    opacity: card.active ? 1 : 0.45,
                    child: Container(
                      decoration: BoxDecoration(
                        color: PcgColors.white,
                        border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(card.text, style: PcgText.body(size: 15, weight: FontWeight.w500)),
                                if (card.type == CardType.players)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      List.generate(card.slots, (_) => 'jugador').join(' → '),
                                      style: PcgText.body(size: 12, color: PcgColors.ink.withValues(alpha: 0.55)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            children: [
                              GestureDetector(
                                onTap: () => onToggleCard(card.id),
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: PcgColors.ink, width: 2),
                                    borderRadius: BorderRadius.circular(6),
                                    color: card.active ? PcgColors.success : PcgColors.white,
                                  ),
                                  child: Text(
                                    card.active ? '✓' : '',
                                    style: const TextStyle(color: PcgColors.cream, fontSize: 15, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                              if (!card.isDefault)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: GestureDetector(
                                    onTap: () => _confirmDelete(context, card),
                                    child: const Text('🗑', style: TextStyle(color: PcgColors.primary, fontSize: 16)),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (canAddCards)
                PillButton(
                  label: '+ Nueva carta',
                  onPressed: onAddCard,
                  background: PcgColors.secondary,
                  withShadow: false,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
