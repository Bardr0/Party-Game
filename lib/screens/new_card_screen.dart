import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// "Nueva carta": tipo General / Entre jugadores + texto, calcada de la
/// sección `isNewCard` del HTML de referencia.
///
/// Cuando [isRuleCollection] es true (colección REGLAS o similar), añade un
/// campo de nombre para la regla: al guardar se crea automáticamente también
/// su carta de anulación ligada.
class NewCardScreen extends StatefulWidget {
  const NewCardScreen({
    super.key,
    required this.onBack,
    required this.onSave,
    this.isRuleCollection = false,
  });

  final VoidCallback onBack;
  final void Function({required String text, required CardType type, String? ruleName}) onSave;
  final bool isRuleCollection;

  @override
  State<NewCardScreen> createState() => _NewCardScreenState();
}

class _NewCardScreenState extends State<NewCardScreen> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _ruleNameController = TextEditingController();
  CardType _type = CardType.general;

  @override
  void dispose() {
    _textController.dispose();
    _ruleNameController.dispose();
    super.dispose();
  }

  void _save() {
    widget.onSave(
      text: _textController.text,
      type: _type,
      ruleName: widget.isRuleCollection ? _ruleNameController.text : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPlayers = _type == CardType.players;
    final isRule = widget.isRuleCollection;

    Widget typeButton(String label, CardType type) {
      final isActive = _type == type;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _type = type),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isActive ? PcgColors.tertiary : PcgColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PcgColors.ink, width: pcgBorderW),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: PcgText.heading(size: 14, color: isActive ? PcgColors.cream : PcgColors.ink, weight: FontWeight.w600),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              RoundIconButton(icon: '←', onPressed: widget.onBack),
              const SizedBox(width: 12),
              Text('Nueva carta', style: PcgText.heading(size: 22)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              if (isRule) ...[
                Text(
                  'Nombre de la regla',
                  style: PcgText.body(size: 13, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: PcgColors.white,
                    border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: TextField(
                    controller: _ruleNameController,
                    style: PcgText.body(size: 15),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      hintText: 'Ej: Avión',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Al guardar se crea también, automáticamente, la carta que anula esta regla.',
                  style: PcgText.body(size: 12, color: PcgColors.ink.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 16),
              ] else
                Row(
                  children: [
                    typeButton('General', CardType.general),
                    const SizedBox(width: 10),
                    typeButton('Entre jugadores', CardType.players),
                  ],
                ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: PcgColors.white,
                  border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(4),
                child: TextField(
                  controller: _textController,
                  minLines: 5,
                  maxLines: 8,
                  style: PcgText.body(size: 15),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(10),
                    hintText: isRule
                        ? 'Describe qué debe hacer el grupo mientras la regla esté en pie...'
                        : (isPlayers
                            ? 'Ej: es más probable que llegue tarde a todo'
                            : 'Escribe el texto de la carta...'),
                  ),
                ),
              ),
              if (isPlayers && !isRule)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Se mostrará así: jugador → jugador',
                    textAlign: TextAlign.center,
                    style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.6)),
                  ),
                ),
              const SizedBox(height: 16),
              PillButton(
                label: 'Guardar carta',
                onPressed: _save,
                background: PcgColors.success,
                shadowOffset: const Offset(4, 4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
