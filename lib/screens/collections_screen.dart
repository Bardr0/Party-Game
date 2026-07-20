import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/diagonal_stripes.dart';
import '../widgets/entrance_animations.dart';

enum _CollectionsTab { breakTab, installed, active, all }

/// Emoji temático usado como portada por defecto cuando la colección no
/// tiene una imagen propia. Cubre las colecciones de fábrica; el resto usa
/// un emoji genérico.
String _defaultPackEmoji(String name) {
  const emojis = {
    '¿CUAL DE MIS AMIGO?': '👥',
    'YO NUNCA NUNCA': '🙈',
    'RETOS': '🔥',
    'RITMO A GO GO': '🎵',
    'DEBATIENDO': '🗣️',
    'CHISMOSEO': '🤭',
    'REGLAS': '📜',
  };
  return emojis[name.toUpperCase()] ?? '🎴';
}

/// Pantalla "Colecciones": sidebar con tabs + grid de colecciones, calcada de
/// la sección `isCollections` del HTML de referencia.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({
    super.key,
    required this.packs,
    required this.onBack,
    required this.onToggleSelected,
    required this.onToggleBreakSelected,
    required this.onOpenPack,
    required this.onDeletePack,
    required this.onNewPack,
    required this.onStartGame,
  });

  final List<CollectionPack> packs;
  final VoidCallback onBack;
  final ValueChanged<String> onToggleSelected;
  final ValueChanged<String> onToggleBreakSelected;
  final ValueChanged<String> onOpenPack;
  final ValueChanged<String> onDeletePack;
  final VoidCallback onNewPack;
  final VoidCallback onStartGame;

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  _CollectionsTab _tab = _CollectionsTab.active;
  bool _sidebarCollapsed = false;
  bool _sidebarHoverOpen = false;

  String? _previewPackId;
  String? _holdingId;
  int _holdStartedAt = 0;
  Timer? _holdTimer;
  Timer? _previewTimer;

  @override
  void dispose() {
    _holdTimer?.cancel();
    _previewTimer?.cancel();
    super.dispose();
  }

  bool get _isBreakTab => _tab == _CollectionsTab.breakTab;

  List<CollectionPack> get _visiblePacks {
    switch (_tab) {
      case _CollectionsTab.installed:
        return const [];
      case _CollectionsTab.all:
        return widget.packs;
      case _CollectionsTab.breakTab:
        return widget.packs.where((p) => p.breakSelected).toList();
      case _CollectionsTab.active:
        // Las colecciones marcadas para break tienen su propia pestaña: aquí
        // solo se muestran las activas que NO estén en break.
        return widget.packs
            .where((p) => p.selected && !p.breakSelected)
            .toList();
    }
  }

  void _hidePreview() {
    _previewTimer?.cancel();
    _previewTimer = null;
    if (mounted) setState(() => _previewPackId = null);
  }

  void _startHold(String id) {
    _holdTimer?.cancel();
    _previewTimer?.cancel();
    setState(() => _previewPackId = null);
    _holdingId = id;
    _holdStartedAt = DateTime.now().millisecondsSinceEpoch;
    _holdTimer = Timer(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      setState(() => _previewPackId = id);
      _previewTimer = Timer(const Duration(milliseconds: 2500), _hidePreview);
    });
  }

  void _endHold(String id) {
    if (_holdingId != id) return;
    final elapsed = DateTime.now().millisecondsSinceEpoch - _holdStartedAt;
    final previewWasOpen = _previewPackId == id;
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdingId = null;
    _holdStartedAt = 0;
    if (!previewWasOpen && elapsed < 1000) {
      widget.onToggleSelected(id);
    }
  }

  void _cancelHold(String id) {
    if (_holdingId != id) return;
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdingId = null;
    _holdStartedAt = 0;
  }

  Future<void> _confirmDelete(CollectionPack pack) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar colección'),
        content: Text('¿Borrar "${pack.name}" y todas sus cartas?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      widget.onDeletePack(pack.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            children: [
              RoundIconButton(icon: '←', onPressed: widget.onBack),
              const SizedBox(width: 12),
              Text('Colecciones', style: PcgText.heading(size: 24)),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSidebar(),
              Expanded(child: _buildMain()),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: PillButton(
            label: 'INICIAR PARTIDA',
            onPressed: widget.onStartGame,
          ),
        ),
      ],
    );
  }

  Widget _buildSidebar() {
    final expanded = !_sidebarCollapsed || _sidebarHoverOpen;

    Widget tabButton(String label, _CollectionsTab tab) {
      final isActive = _tab == tab;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: () => setState(() => _tab = tab),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: isActive ? PcgColors.tertiary : PcgColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PcgColors.ink, width: pcgBorderW),
            ),
            child: Text(
              label,
              style: PcgText.heading(
                size: 13,
                color: isActive ? PcgColors.cream : PcgColors.ink,
              ),
            ),
          ),
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) {
        if (_sidebarCollapsed) setState(() => _sidebarHoverOpen = true);
      },
      onExit: (_) {
        if (_sidebarCollapsed) setState(() => _sidebarHoverOpen = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: expanded ? 118 : 42,
        padding: const EdgeInsets.only(left: 12, top: 12, bottom: 12),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                onTap: () => setState(() {
                  _sidebarCollapsed = !_sidebarCollapsed;
                  _sidebarHoverOpen = false;
                }),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: PcgColors.cream,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: PcgColors.ink, width: pcgBorderW),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.style_rounded,
                    color: PcgColors.ink,
                    size: 22,
                  ),
                ),
              ),
              if (expanded) ...[
                tabButton('Break', _CollectionsTab.breakTab),
                tabButton('Instaladas', _CollectionsTab.installed),
                tabButton('Activas', _CollectionsTab.active),
                tabButton('Todas', _CollectionsTab.all),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMain() {
    if (_tab == _CollectionsTab.installed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 20, 20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: PcgColors.white,
            border: Border.all(color: PcgColors.ink, width: pcgBorderW),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'La vista de instaladas quedará disponible más adelante.',
            style: PcgText.body(
              size: 14,
              weight: FontWeight.w400,
            ).copyWith(height: 1.5),
          ),
        ),
      );
    }

    final packs = _visiblePacks;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 12, 20, 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = (constraints.maxWidth - 12) / 2;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < packs.length; i++)
                    SizedBox(
                      width: itemWidth,
                      child: SlideIn(child: _buildPackCard(packs[i], i)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _buildNewPackButton(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPackCard(CollectionPack pack, int index) {
    final isChecked = pack.selected;
    final coverColor =
        PcgColors.coverColors[index % PcgColors.coverColors.length];
    final showPreview = _previewPackId == pack.id;

    return GestureDetector(
      onTapDown: (_) => _startHold(pack.id),
      onTapUp: (_) => _endHold(pack.id),
      onTapCancel: () => _cancelHold(pack.id),
      child: Opacity(
        opacity: (_isBreakTab && !isChecked) ? 0.45 : 1.0,
        child: Container(
        decoration: BoxDecoration(
          color: PcgColors.white,
          border: Border.all(
            color: isChecked ? PcgColors.success : PcgColors.ink,
            width: isChecked ? pcgBorderW : pcgBorderW,
          ),
          borderRadius: BorderRadius.circular(pcgCardRadius),
        ),
        padding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: PcgColors.ink, width: 2),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: pack.coverImageBytes != null
                                ? Image.memory(
                                    pack.coverImageBytes!,
                                    fit: BoxFit.cover,
                                  )
                                : Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      DiagonalStripes(color: coverColor),
                                      Center(
                                        child: Text(
                                          _defaultPackEmoji(pack.name),
                                          style: const TextStyle(fontSize: 44),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          Positioned(
                            top: 8,
                            right: 40,
                            child: GestureDetector(
                              onTap: () =>
                                  widget.onToggleBreakSelected(pack.id),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: pack.breakSelected
                                      ? PcgColors.tertiary
                                      : PcgColors.white,
                                  border: Border.all(
                                    color: PcgColors.ink,
                                    width: 2,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '⚡',
                                  style: TextStyle(
                                    color: pack.breakSelected
                                        ? PcgColors.cream
                                        : PcgColors.ink,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isChecked
                                    ? PcgColors.success
                                    : PcgColors.white,
                                border: Border.all(
                                  color: PcgColors.ink,
                                  width: 2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isChecked ? '✓' : '',
                                style: const TextStyle(
                                  color: PcgColors.cream,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  pack.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PcgText.heading(size: 16, weight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  '${pack.cards.where((c) => c.active).length}/${pack.cards.length} activas',
                  style: PcgText.body(
                    size: 12,
                    color: PcgColors.ink.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => widget.onOpenPack(pack.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: PcgColors.cream,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PcgColors.ink, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Editar',
                            style: PcgText.body(
                              size: 12,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!pack.isDefault)
                      GestureDetector(
                        onTap: () => _confirmDelete(pack),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            '🗑',
                            style: TextStyle(
                              color: PcgColors.primary,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (showPreview)
              Positioned.fill(
                child: Container(
                  margin: const EdgeInsets.all(10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: PcgColors.ink.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(pcgCardRadius),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pack.name.toUpperCase(),
                        style: PcgText.heading(
                          size: 15,
                          color: PcgColors.cream,
                          weight: FontWeight.w700,
                        ).copyWith(height: 1.2),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        pack.description,
                        style: PcgText.body(
                          size: 12,
                          color: PcgColors.cream,
                        ).copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Mantén presionado 1 segundo para ver esto',
                        style: PcgText.body(
                          size: 11,
                          color: PcgColors.cream.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildNewPackButton() {
    return GestureDetector(
      onTap: widget.onNewPack,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: PcgColors.quaternary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: PcgColors.ink, width: pcgBorderW),
        ),
        alignment: Alignment.center,
        child: Text(
          '+ Nueva colección',
          style: PcgText.heading(size: 15, weight: FontWeight.w600),
        ),
      ),
    );
  }

}
