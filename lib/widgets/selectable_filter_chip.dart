import 'package:flutter/material.dart';

import '../theme.dart';

/// Chip seleccionable con el mismo estilo visual (borde de 3px, pill shape)
/// que ya se usa en toda la app (ver `PillButton`/tabs de
/// `CollectionsScreen`). Compartido entre la barra de filtros del
/// marketplace ([MarketplaceScreen]) y la de colecciones instaladas
/// ([CollectionsScreen]), para no duplicar el mismo widget dos veces.
class SelectableFilterChip extends StatelessWidget {
  const SelectableFilterChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? PcgColors.tertiary : PcgColors.white,
          border: Border.all(color: PcgColors.ink, width: 2),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: PcgText.body(
            size: 13,
            color: selected ? PcgColors.cream : PcgColors.ink,
            weight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
