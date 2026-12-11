import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/marketplace_service.dart';
import '../services/require_auth.dart';
import '../theme.dart';
import '../widgets/collapsible_filter_group.dart';
import '../widgets/diagonal_stripes.dart';
import '../widgets/entrance_animations.dart';
import '../widgets/selectable_filter_chip.dart';
import 'auth/profile_screen.dart';
import 'marketplace/marketplace_screen.dart';
import 'plans_screen.dart';

enum _CollectionsTab { breakTab, installed, active, all }

/// Mismo catálogo fijo de `categories` que usa el marketplace (ids
/// confirmados contra la tabla real: 1=fiesta_bebida, 2=reto,
/// 3=pregunta_votacion, 4=romantico_parejas, 5=humor, 6=confesiones,
/// 7=entre_jugadores). Se hardcodea acá en vez de pedirlo a
/// `MarketplaceService.fetchCategories()` porque `CollectionsScreen` es la
/// pantalla central del juego offline: no debería depender de red para
/// filtrar colecciones que ya están instaladas localmente.
const Map<int, String> _localCategoryLabels = {
  1: 'Fiesta y bebida',
  2: 'Retos',
  3: 'Preguntas y votación',
  4: 'Romántico y parejas',
  5: 'Humor',
  6: 'Confesiones',
  7: 'Entre jugadores',
};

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
    required this.userId,
    required this.onBack,
    required this.onToggleSelected,
    required this.onToggleBreakSelected,
    required this.onOpenPack,
    required this.onDeletePack,
    required this.onNewPack,
    required this.onStartGame,
    required this.onDownloadPack,
    required this.onMarketplaceCollectionDeleted,
  });

  final List<CollectionPack> packs;

  /// Id de la cuenta actualmente autenticada — ver
  /// `CollectionPack.marketplaceOwnerId`: distingue colecciones
  /// genuinamente "instaladas" (descargadas de otra cuenta) de las
  /// publicadas por el propio usuario, para la pestaña "Instaladas".
  final String userId;

  final VoidCallback onBack;
  final ValueChanged<String> onToggleSelected;
  final ValueChanged<String> onToggleBreakSelected;
  final ValueChanged<String> onOpenPack;
  final ValueChanged<String> onDeletePack;
  final VoidCallback onNewPack;
  final VoidCallback onStartGame;

  /// Se llama cuando el usuario descarga una colección del marketplace
  /// (desde MarketplaceDetailScreen, vía MarketplaceScreen). GameShell hace
  /// la conversión a CollectionPack/PackCard y la agrega a su estado, igual
  /// que hace con `onNewPack`.
  final void Function(MarketplaceCollectionDetail detail, Uint8List? coverImageBytes) onDownloadPack;

  /// Ver `MarketplaceScreen.onCollectionDeleted` / `GameShell._onMarketplaceCollectionDeleted`.
  final ValueChanged<String> onMarketplaceCollectionDeleted;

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

  /// `null` = "Todas" (sin filtrar). Se aplican DESPUÉS del filtro de
  /// pestaña (ver [_visiblePacks]), no duplicando la lógica de cada
  /// `case` — el filtro de categoría/idioma es el mismo sin importar qué
  /// pestaña esté activa.
  int? _categoryFilter;
  String? _languageFilter;

  /// El bloque de chips de categoría arranca colapsado (solo se ve un
  /// botón con la selección actual) y se expande/cierra al tocarlo — no
  /// se muestran las 7 categorías todo el tiempo. El grid de colecciones
  /// de abajo (ver `_buildMain`) no depende de este estado ni de
  /// `_categoryFilter`: su ancho de tarjeta sale siempre del ancho de
  /// pantalla disponible, nunca de cuántos resultados hay ni de si el
  /// filtro está abierto o cerrado.
  bool _categoryFilterExpanded = false;

  /// Mismo criterio que [_categoryFilterExpanded] pero para el grupo de
  /// idioma (solo visible cuando [_installedLanguages] tiene más de uno).
  bool _languageFilterExpanded = false;

  @override
  void dispose() {
    _holdTimer?.cancel();
    _previewTimer?.cancel();
    super.dispose();
  }

  bool get _isBreakTab => _tab == _CollectionsTab.breakTab;

  List<CollectionPack> get _tabFilteredPacks {
    switch (_tab) {
      case _CollectionsTab.installed:
        // "Instaladas" = descargadas del marketplace de OTRA cuenta. Las que
        // el propio usuario publicó también quedan con `marketplaceCollectionId`
        // seteado (ver `GameShell._onCollectionPublished`), pero esas no las
        // "instaló" — las creó él mismo, así que no cuentan acá.
        return widget.packs
            .where((p) => p.marketplaceCollectionId != null && p.marketplaceOwnerId != widget.userId)
            .toList();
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

  /// Colecciones de la pestaña activa, filtradas por categoría/idioma si
  /// hay alguno seleccionado. Un único punto de filtrado para las 4
  /// pestañas, en vez de repetir la condición en cada `case` de
  /// [_tabFilteredPacks].
  List<CollectionPack> get _visiblePacks {
    return _tabFilteredPacks.where((p) {
      if (_categoryFilter != null && p.categoryId != _categoryFilter) return false;
      if (_languageFilter != null && p.language != _languageFilter) return false;
      return true;
    }).toList();
  }

  /// Las 7 categorías fijas del catálogo (mismo que usa `MarketplaceScreen`),
  /// siempre visibles — a diferencia del idioma (ver [_installedLanguages]),
  /// el catálogo de categorías es fijo y conocido de antemano, así que
  /// mostrarlo completo es más predecible para el usuario y mantiene el
  /// mismo componente/experiencia entre ambas pantallas.
  List<int> get _allCategoryIds {
    final ids = _localCategoryLabels.keys.toList();
    ids.sort();
    return ids;
  }

  /// Idiomas presentes entre las colecciones instaladas. El filtro de
  /// idioma solo se muestra si hay más de uno (punto 2 del pedido: mientras
  /// todo sea 'es', mostrar un único chip "ES" no aporta nada — se vuelve
  /// visible solo cuando aparece una colección descargada en otro idioma).
  List<String> get _installedLanguages {
    final langs = widget.packs.map((p) => p.language).toSet().toList();
    langs.sort();
    return langs;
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

  /// Ícono de planes (header): con sesión activa abre PlansScreen.
  /// `requireAuth` queda como defensa adicional, aunque con el login
  /// obligatorio de AuthGate siempre hay sesión activa para cuando se llega
  /// a esta pantalla.
  void _openPlans(BuildContext context) {
    requireAuth(context, () {
      Navigator.of(context).push(
        phoneFrameRoute((_) => const PlansScreen()),
      );
    });
  }

  /// Ícono de perfil (header): con sesión activa abre ProfileScreen
  /// (username, correo, y demás datos básicos de la cuenta). Separado del
  /// ícono de planes: éste es solo para ver/gestionar los datos de la
  /// cuenta, no la suscripción.
  void _openProfile(BuildContext context) {
    requireAuth(context, () {
      Navigator.of(context).push(
        phoneFrameRoute((_) => const ProfileScreen()),
      );
    });
  }

  /// Ícono de marketplace (header): navegable sin sesión (las colecciones
  /// `approved` son de lectura pública); solo "Descargar" exigirá login más
  /// adelante.
  void _openMarketplace(BuildContext context) {
    Navigator.of(context).push(
      phoneFrameRoute(
        (_) => MarketplaceScreen(
          userId: widget.userId,
          onPackDownloaded: widget.onDownloadPack,
          onCollectionDeleted: widget.onMarketplaceCollectionDeleted,
        ),
      ),
    );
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
              Expanded(
                child: Text('Colecciones', style: PcgText.heading(size: 24)),
              ),
              RoundIconButton(icon: '🛍️', onPressed: () => _openMarketplace(context)),
              const SizedBox(width: 8),
              RoundIconButton(icon: '👤', onPressed: () => _openProfile(context)),
              const SizedBox(width: 8),
              RoundIconButton(icon: '💳', onPressed: () => _openPlans(context)),
            ],
          ),
        ),
        _buildFiltersBar(),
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

  /// Barra de filtros (categoría/idioma) sobre el grid, debajo del header —
  /// se muestra en las 4 pestañas por igual (incluida "Instaladas", ya con
  /// contenido real). Ambos grupos arrancan colapsados (solo un botón con la
  /// selección actual + flecha) y se expanden al tocarlos — mismo componente
  /// que usa `MarketplaceScreen` (ver [CollapsibleFilterGroup]), para que las
  /// dos pantallas guarden la misma proporción entre filtros y grid. El de
  /// idioma sigue siendo condicional (ver [_installedLanguages]) porque, a
  /// diferencia de categoría, sus valores posibles no son un catálogo fijo
  /// conocido de antemano.
  Widget _buildFiltersBar() {
    final languages = _installedLanguages;
    // Con un solo idioma instalado, un chip único "ES" no aporta nada — el
    // filtro se vuelve visible recién cuando hay más de un idioma entre las
    // colecciones instaladas.
    final showLanguageFilter = languages.length > 1;
    final selectedCategoryLabel = _categoryFilter == null ? 'Todas' : _localCategoryLabels[_categoryFilter]!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CollapsibleFilterGroup(
            label: 'Categoría',
            selectedLabel: selectedCategoryLabel,
            expanded: _categoryFilterExpanded,
            onToggle: () => setState(() => _categoryFilterExpanded = !_categoryFilterExpanded),
            children: [
              SelectableFilterChip(
                label: 'Todas',
                selected: _categoryFilter == null,
                onTap: () => setState(() => _categoryFilter = null),
              ),
              for (final id in _allCategoryIds)
                SelectableFilterChip(
                  label: _localCategoryLabels[id]!,
                  selected: _categoryFilter == id,
                  onTap: () => setState(() => _categoryFilter = id),
                ),
            ],
          ),
          if (showLanguageFilter) ...[
            const SizedBox(height: 12),
            CollapsibleFilterGroup(
              label: 'Idioma',
              selectedLabel: _languageFilter == null ? 'Todos' : _languageFilter!.toUpperCase(),
              expanded: _languageFilterExpanded,
              onToggle: () => setState(() => _languageFilterExpanded = !_languageFilterExpanded),
              children: [
                SelectableFilterChip(
                  label: 'Todos',
                  selected: _languageFilter == null,
                  onTap: () => setState(() => _languageFilter = null),
                ),
                for (final lang in languages)
                  SelectableFilterChip(
                    label: lang.toUpperCase(),
                    selected: _languageFilter == lang,
                    onTap: () => setState(() => _languageFilter = lang),
                  ),
              ],
            ),
          ],
        ],
      ),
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
        // Padding horizontal simétrico (antes solo tenía `left`, sin `right`):
        // con el riel colapsado a 42px de ancho, ese hueco faltante dejaba
        // menos espacio del lado derecho que del izquierdo para el botón del
        // ícono de abajo, y su propio padding interno (ver más abajo) no
        // alcanzaba a contener el ícono de 22px — se veía recortado/corrido
        // hacia un lado ("descuadrado") en vez de centrado. Con ambos anchos
        // ajustados a la medida exacta del riel, el botón queda cuadrado y
        // centrado en los dos estados (expandido/colapsado).
        padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 6, vertical: 12),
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
                  padding: EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: expanded ? 10 : 4,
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
    final packs = _visiblePacks;

    if (_tab == _CollectionsTab.installed && packs.isEmpty) {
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
            'Todavía no descargaste ninguna colección del marketplace.',
            style: PcgText.body(
              size: 14,
              weight: FontWeight.w400,
            ).copyWith(height: 1.5),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 12, 20, 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = gridItemWidth(constraints.maxWidth);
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
              // "+ Nueva colección" no aplica a "Instaladas": esas colecciones
              // se descargan del marketplace, no se crean acá.
              if (_tab != _CollectionsTab.installed) ...[
                const SizedBox(height: 12),
                _buildNewPackButton(),
              ],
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
                          // Categoría en la portada (punto 1 del pedido).
                          // `null` (colecciones creadas por el usuario sin
                          // categoría todavía) simplemente no muestra nada acá.
                          if (pack.categoryId != null)
                            Positioned(
                              left: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: PcgColors.ink.withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _localCategoryLabels[pack.categoryId]!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PcgText.body(size: 10, color: PcgColors.cream, weight: FontWeight.w600),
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
                // Dato informativo, no un filtro/orden (punto 3 del pedido:
                // "más descargado"/"mejor puntuado" no tienen sentido fuera
                // del marketplace remoto) — solo aparece en colecciones
                // descargadas, que son las únicas con un rating real detrás.
                if (pack.marketplaceCollectionId != null && pack.ratingAvg != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '⭐ ${pack.ratingAvg!.toStringAsFixed(1)} en el marketplace',
                      style: PcgText.body(size: 11, color: PcgColors.ink.withValues(alpha: 0.5)),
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
