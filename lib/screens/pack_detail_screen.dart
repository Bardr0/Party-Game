import 'package:flutter/material.dart';

import '../models.dart';
import '../services/marketplace_error_messages.dart';
import '../services/marketplace_service.dart';
import '../services/require_auth.dart';
import '../theme.dart';

/// Detalle de una colección: lista de cartas con toggle activa/inactiva y
/// borrado, calcado de la sección `isPackDetail` del HTML de referencia.
/// También permite publicar la colección al marketplace de Supabase (ver
/// [MarketplaceService]), si tiene al menos una carta activa y no es de
/// fábrica.
class PackDetailScreen extends StatefulWidget {
  const PackDetailScreen({
    super.key,
    required this.pack,
    required this.onBack,
    required this.onToggleCard,
    required this.onDeleteCard,
    required this.onAddCard,
    this.marketplaceService,
  });

  final CollectionPack pack;
  final VoidCallback onBack;
  final ValueChanged<String> onToggleCard;
  final ValueChanged<String> onDeleteCard;
  final VoidCallback onAddCard;

  /// Inyectable para tests; en la app real usa el `MarketplaceService()` por
  /// defecto.
  final MarketplaceService? marketplaceService;

  @override
  State<PackDetailScreen> createState() => _PackDetailScreenState();
}

class _PackDetailScreenState extends State<PackDetailScreen> {
  late final MarketplaceService _marketplaceService =
      widget.marketplaceService ?? MarketplaceService();

  bool _publishing = false;

  Future<List<MarketplaceCategory>>? _categoriesFuture;
  int? _selectedCategoryId;
  String _selectedLanguage = 'es';
  String? _selectedAgeRating;

  CollectionPack get pack => widget.pack;

  bool get _canPublish => !pack.isDefault && pack.cards.any((c) => c.active);

  /// El botón "Publicar" solo se habilita con categoría Y clasificación de
  /// edad elegidas (punto 5 del pedido) — el idioma ya arranca con un valor
  /// por defecto razonable ('es'), no necesita bloquear el envío.
  bool get _canSubmit => _selectedCategoryId != null && _selectedAgeRating != null;

  @override
  void initState() {
    super.initState();
    if (!pack.isDefault) {
      _categoriesFuture = _marketplaceService.fetchCategories();
    }
  }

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
    if (confirmed == true) widget.onDeleteCard(card.id);
  }

  void _onPublishPressed() {
    if (!_canSubmit) return;
    requireAuth(context, _publish);
  }

  Future<void> _publish() async {
    setState(() => _publishing = true);

    try {
      await _marketplaceService.publishCollection(
        pack,
        categoryId: _selectedCategoryId!,
        language: _selectedLanguage,
        ageRating: _selectedAgeRating!,
      );
      if (!mounted) return;
      await _showResultDialog(
        title: '¡Listo!',
        message: 'Tu colección fue enviada y está en revisión. '
            'Te avisaremos cuando esté disponible en el marketplace.',
      );
    } catch (error) {
      if (!mounted) return;
      await _showResultDialog(
        title: 'No se pudo publicar',
        message: friendlyMarketplaceError(error),
      );
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _showResultDialog({
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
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
              RoundIconButton(icon: '←', onPressed: widget.onBack),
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
              if (_canPublish) ...[
                _buildPublishSection(context),
                const SizedBox(height: 16),
              ],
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
                                onTap: () => widget.onToggleCard(card.id),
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
                  onPressed: widget.onAddCard,
                  background: PcgColors.secondary,
                  withShadow: false,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPublishSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PcgColors.white,
        border: Border.all(color: PcgColors.ink, width: pcgBorderW),
        borderRadius: BorderRadius.circular(pcgCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Publicar en el marketplace', style: PcgText.heading(size: 17)),
          const SizedBox(height: 12),
          Text('Categoría', style: PcgText.body(size: 13, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          _buildCategoryDropdown(),
          const SizedBox(height: 16),
          Text('Idioma', style: PcgText.body(size: 13, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              _SelectableChip(
                label: 'Español',
                selected: _selectedLanguage == 'es',
                onTap: () => setState(() => _selectedLanguage = 'es'),
              ),
              _SelectableChip(
                label: 'English',
                selected: _selectedLanguage == 'en',
                onTap: () => setState(() => _selectedLanguage = 'en'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Clasificación de edad', style: PcgText.body(size: 13, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SelectableChip(
                key: const Key('ageRatingFamilyChip'),
                label: 'Familiar',
                selected: _selectedAgeRating == 'family',
                onTap: () => setState(() => _selectedAgeRating = 'family'),
              ),
              _SelectableChip(
                key: const Key('ageRatingTeenChip'),
                label: 'Adolescentes',
                selected: _selectedAgeRating == 'teen',
                onTap: () => setState(() => _selectedAgeRating = 'teen'),
              ),
              _SelectableChip(
                key: const Key('ageRatingAdultChip'),
                label: 'Adultos',
                selected: _selectedAgeRating == 'adult',
                onTap: () => setState(() => _selectedAgeRating = 'adult'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Elegí la clasificación que refleje el contenido real de la colección '
            '(ej. retos con alcohol o contenido sexual → "Adultos").',
            style: PcgText.body(size: 12, color: PcgColors.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 16),
          PillButton(
            key: const Key('publishToMarketplaceButton'),
            label: _publishing ? 'Publicando...' : 'Publicar en el marketplace',
            onPressed: (_publishing || !_canSubmit) ? null : _onPublishPressed,
            background: PcgColors.tertiary,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return FutureBuilder<List<MarketplaceCategory>>(
      future: _categoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: PcgColors.ink),
            ),
          );
        }
        if (snapshot.hasError) {
          return Text(
            'No se pudieron cargar las categorías.',
            style: PcgText.body(size: 13, color: PcgColors.primary),
          );
        }
        final categories = snapshot.data ?? const [];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: PcgColors.ink, width: 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              key: const Key('publishCategoryDropdown'),
              isExpanded: true,
              value: _selectedCategoryId,
              hint: Text('Elegí una categoría', style: PcgText.body(size: 14)),
              items: [
                for (final category in categories)
                  DropdownMenuItem(value: category.id, child: Text(category.label)),
              ],
              onChanged: (id) => setState(() => _selectedCategoryId = id),
            ),
          ),
        );
      },
    );
  }
}

/// Chip seleccionable con el mismo estilo de borde/sombra del resto de la
/// app, usado para los selectores de idioma y clasificación de edad.
class _SelectableChip extends StatelessWidget {
  const _SelectableChip({super.key, required this.label, required this.selected, required this.onTap});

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
          color: selected ? PcgColors.quaternary : PcgColors.white,
          border: Border.all(color: PcgColors.ink, width: 2),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: PcgText.body(size: 13, weight: selected ? FontWeight.w700 : FontWeight.w400),
        ),
      ),
    );
  }
}
