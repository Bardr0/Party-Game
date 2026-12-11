import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/dashed_border.dart';
import '../widgets/entrance_animations.dart';

/// "¿Quién juega?" — primera pantalla del flujo, calcada de la sección
/// `isPlayers` del HTML de referencia.
class PlayersScreen extends StatefulWidget {
  const PlayersScreen({
    super.key,
    required this.players,
    required this.onAddPlayer,
    required this.onRemovePlayer,
    required this.onNext,
  });

  final List<Player> players;
  final ValueChanged<String> onAddPlayer;
  final ValueChanged<String> onRemovePlayer;
  final VoidCallback onNext;

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends State<PlayersScreen> {
  final List<TextEditingController> _controllers = [];
  final List<FocusNode> _focusNodes = [];

  @override
  void initState() {
    super.initState();
    _appendBox();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  /// Añade un cuadro vacío al final. No llama a setState: se usa tanto desde
  /// initState como dentro de bloques setState ya abiertos.
  void _appendBox() {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    controller.addListener(() => _handleTextChanged(controller));
    focusNode.addListener(() => _handleFocusChanged(controller, focusNode));
    _controllers.add(controller);
    _focusNodes.add(focusNode);
  }

  void _handleTextChanged(TextEditingController controller) {
    // En cuanto se empieza a escribir en el último cuadro, se abre el
    // siguiente automáticamente: no hace falta presionar Enter.
    if (_controllers.isNotEmpty &&
        _controllers.last == controller &&
        controller.text.isNotEmpty) {
      setState(_appendBox);
    }
  }

  void _handleFocusChanged(TextEditingController controller, FocusNode focusNode) {
    if (focusNode.hasFocus) return;
    // Se difiere al siguiente frame: este callback corre DENTRO de
    // focusNode.notifyListeners() (se está notificando la pérdida de foco de
    // este mismo FocusNode), y llamar a su propio dispose() mientras esa
    // notificación sigue en curso más arriba en la pila revienta la aserción
    // `_notificationCallStackDepth == 0` de ChangeNotifier/FocusNode. El
    // post-frame callback espera a que esa notificación termine antes de
    // tocar el FocusNode.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final name = controller.text.trim();
      if (name.isEmpty) return;
      final index = _controllers.indexOf(controller);
      if (index == -1) return;
      widget.onAddPlayer(name);
      setState(() {
        _controllers.removeAt(index);
        _focusNodes.removeAt(index).dispose();
        controller.dispose();
        if (_controllers.isEmpty) _appendBox();
      });
    });
  }

  /// Confirma cualquier nombre a medio escribir (sin perder el foco todavía)
  /// antes de avanzar, para no perder un nombre por no haber tabulado fuera.
  void _flushPendingAndProceed() {
    for (final controller in List<TextEditingController>.from(_controllers)) {
      final name = controller.text.trim();
      if (name.isNotEmpty) widget.onAddPlayer(name);
    }
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount =
        _controllers.where((c) => c.text.trim().isNotEmpty).length;
    final canProceed = widget.players.length + pendingCount >= 2;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 8),
          child: Column(
            children: [
              Text('¿Quién juega?', style: PcgText.heading(size: 32)),
              const SizedBox(height: 6),
              Text(
                'Agrega los nombres de los jugadores',
                style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              for (final player in widget.players)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PopIn(
                    child: Container(
                      decoration: BoxDecoration(
                        color: PcgColors.white,
                        border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              player.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PcgText.body(size: 16, weight: FontWeight.w600),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => widget.onRemovePlayer(player.id),
                            child: Text(
                              '×',
                              style: TextStyle(
                                color: PcgColors.primary,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              for (var i = 0; i < _controllers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DashedBorderBox(
                    child: TextField(
                      controller: _controllers[i],
                      focusNode: _focusNodes[i],
                      onSubmitted: (_) => _focusNodes[i].unfocus(),
                      style: PcgText.body(size: 16),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        hintText: 'Nombre del jugador...',
                        hintStyle: PcgText.body(size: 16, color: PcgColors.ink.withValues(alpha: 0.55)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            children: [
              if (canProceed) PillButton(label: 'Siguiente', onPressed: _flushPendingAndProceed),
              SizedBox(height: canProceed ? 0 : 8),
              Text(
                canProceed ? '' : 'Mínimo 2 jugadores para continuar',
                textAlign: TextAlign.center,
                style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.5)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
