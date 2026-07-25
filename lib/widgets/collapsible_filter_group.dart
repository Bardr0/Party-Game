import 'package:flutter/material.dart';

import '../theme.dart';

/// Grupo de filtro colapsable: una fila de encabezado ("Etiqueta: valor
/// elegido" + flecha) que al tocarla expande/cierra un [Wrap] de chips
/// debajo. Arranca colapsado por defecto en ambos usos (`CollectionsScreen`,
/// `MarketplaceScreen`) para que la lista de resultados quede más arriba en
/// pantalla en vez de competir por espacio con 4 grupos de filtros siempre
/// desplegados.
class CollapsibleFilterGroup extends StatelessWidget {
  const CollapsibleFilterGroup({
    super.key,
    required this.label,
    required this.selectedLabel,
    required this.expanded,
    required this.onToggle,
    required this.children,
  });

  final String label;
  final String selectedLabel;
  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onToggle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$label: $selectedLabel',
                style: PcgText.body(size: 12, weight: FontWeight.w700, color: PcgColors.ink.withValues(alpha: 0.7)),
              ),
              const SizedBox(width: 4),
              Icon(
                expanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: PcgColors.ink.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ],
    );
  }
}
