import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/block_service.dart';
import '../../services/marketplace_service.dart';
import '../../services/trust_safety_actions.dart';
import '../../theme.dart';
import '../../widgets/diagonal_stripes.dart';
import '../../widgets/entrance_animations.dart';
import '../../widgets/selectable_filter_chip.dart';
import 'marketplace_detail_screen.dart';

/// Marketplace: grid de colecciones `approved`, mismo estilo visual que
/// [CollectionsScreen] (portada + rayas diagonales de respaldo, mismo
/// theme), con una barra de filtros (idioma, categoría, clasificación de
/// edad, orden) sobre el grid — ver [MarketplaceFilters].
///
/// Cambiar cualquier filtro o el orden (`_updateFilters`) resetea la
/// paginación y vuelve a cargar desde la primera página: un cursor u offset
/// calculado bajo un WHERE/ORDER BY ya no es válido bajo otro.
///
/// La paginación en sí es responsabilidad de
/// [MarketplaceService.fetchMarketplacePage] (cursor keyset para
/// `mostDownloaded`/`topRated`/`newest`, offset para `trending` vía RPC) —
/// esta pantalla solo guarda el `nextPageToken` opaco que devuelve cada
/// página y lo reenvía al pedir la siguiente cuando el scroll se acerca al
/// final.
///
/// Las colecciones de autores bloqueados (ver [BlockService]) se excluyen
/// directamente en la query/RPC, no después de traerlas — así la paginación
/// sigue siendo correcta.
class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({
    super.key,
    required this.onPackDownloaded,
    this.marketplaceService,
    this.blockService,
  });

  /// Inyectables para tests; en la app real usan sus defaults.
  final MarketplaceService? marketplaceService;
  final BlockService? blockService;

  /// Se reenvía a [MarketplaceDetailScreen]; ver `CollectionsScreen.onDownloadPack`.
  final void Function(MarketplaceCollectionDetail detail, Uint8List? coverImageBytes) onPackDownloaded;

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  late final MarketplaceService _service = widget.marketplaceService ?? MarketplaceService();
  late final BlockService _blockService = widget.blockService ?? BlockService();
  final ScrollController _scrollController = ScrollController();

  final List<MarketplaceListing> _listings = [];
  Set<String> _blockedOwnerIds = const {};
  MarketplacePageToken? _nextPageToken;
  bool _loadingInitial = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;

  MarketplaceFilters _filters = const MarketplaceFilters();
  late final Future<List<MarketplaceCategory>> _categoriesFuture = _service.fetchCategories();

  /// Se incrementa en cada [_loadInitial] (primera página de una búsqueda
  /// nueva). [_loadInitial]/[_loadMore] capturan el valor vigente al
  /// arrancar y lo comparan contra el actual antes de aplicar `setState`:
  /// si cambió mientras esperaban la respuesta (el usuario tocó otro filtro
  /// o `sortBy` antes de que la petición anterior resolviera), la respuesta
  /// vieja se descarta en vez de pisar el estado de la búsqueda nueva. Sin
  /// esto, una respuesta fuera de orden podría además aplicar un
  /// `nextPageToken` calculado para OTRA columna de orden (ej. un cursor de
  /// `downloads_count` reutilizado bajo `bayes_score`), corrompiendo la
  /// paginación en silencio.
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadInitial();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loadingMore || _loadingInitial) return;
    const threshold = 300.0;
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - threshold) {
      _loadMore();
    }
  }

  /// Actualiza [_filters] con [update] y vuelve a cargar desde la primera
  /// página: cambiar cualquier filtro o el orden invalida por completo la
  /// paginación en curso (un cursor/offset calculado para un WHERE/ORDER BY
  /// ya no tiene sentido bajo otro).
  void _updateFilters(MarketplaceFilters Function(MarketplaceFilters current) update) {
    setState(() => _filters = update(_filters));
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final generation = ++_requestGeneration;
    setState(() {
      _loadingInitial = true;
      _errorMessage = null;
    });
    try {
      // Se refresca en cada carga inicial (incluye "reintentar", el cambio
      // de filtros y el refresco al volver de un bloqueo), para reflejar
      // bloqueos nuevos.
      final blockedOwnerIds = await _blockService.fetchBlockedUserIds();
      final page = await _service.fetchMarketplacePage(
        filters: _filters,
        excludeOwnerIds: blockedOwnerIds,
      );
      // Si mientras esperábamos el usuario ya disparó otra búsqueda (otro
      // filtro/sortBy), esta respuesta quedó vieja: se descarta en vez de
      // pisar el estado de la búsqueda nueva (ver doc de `_requestGeneration`).
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _blockedOwnerIds = blockedOwnerIds;
        _listings
          ..clear()
          ..addAll(page.listings);
        _nextPageToken = page.nextPageToken;
        _hasMore = page.hasMore;
        _loadingInitial = false;
      });
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _errorMessage = 'No se pudo cargar el marketplace. Revisa tu conexión e intenta de nuevo.';
        _loadingInitial = false;
      });
    }
  }

  Future<void> _loadMore() async {
    // No incrementa `_requestGeneration`: no es una búsqueda nueva, es la
    // continuación de la que ya está en curso. Si una búsqueda nueva arranca
    // mientras esta espera (`_loadInitial` sí incrementa), la comparación de
    // abajo descarta esta respuesta — evita, por ejemplo, que páginas de
    // "Tendencia" (offset) se agreguen sobre una lista que ya cambió a
    // "Nuevas" (cursor).
    final generation = _requestGeneration;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.fetchMarketplacePage(
        filters: _filters,
        pageToken: _nextPageToken,
        excludeOwnerIds: _blockedOwnerIds,
      );
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _listings.addAll(page.listings);
        _nextPageToken = page.nextPageToken;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (error) {
      // Falla silenciosa en scroll infinito (no se muestra un diálogo por
      // cada intento fallido de cargar más); el usuario puede reintentar
      // simplemente volviendo a hacer scroll.
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _openDetail(MarketplaceListing listing) async {
    // Si desde el detalle se bloqueó al autor, vuelve con `true`: hay que
    // refrescar para que ese autor ya no aparezca.
    final shouldRefresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MarketplaceDetailScreen(
          listing: listing,
          onPackDownloaded: widget.onPackDownloaded,
        ),
      ),
    );
    if (shouldRefresh == true) {
      _loadInitial();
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
              RoundIconButton(icon: '←', onPressed: () => Navigator.of(context).pop()),
              const SizedBox(width: 12),
              Text('Marketplace', style: PcgText.heading(size: 24)),
            ],
          ),
        ),
        _buildFiltersBar(),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildFiltersBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFilterGroupLabel('Idioma'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SelectableFilterChip(
                label: 'Todos',
                selected: _filters.language == null,
                onTap: () => _updateFilters((f) => f.copyWith(language: () => null)),
              ),
              SelectableFilterChip(
                label: 'ES',
                selected: _filters.language == 'es',
                onTap: () => _updateFilters((f) => f.copyWith(language: () => 'es')),
              ),
              SelectableFilterChip(
                label: 'EN',
                selected: _filters.language == 'en',
                onTap: () => _updateFilters((f) => f.copyWith(language: () => 'en')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildFilterGroupLabel('Categoría'),
          const SizedBox(height: 6),
          _buildCategoryChips(),
          const SizedBox(height: 12),
          _buildFilterGroupLabel('Clasificación de edad'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SelectableFilterChip(
                label: 'Todas',
                selected: _filters.ageRating == null,
                onTap: () => _updateFilters((f) => f.copyWith(ageRating: () => null)),
              ),
              SelectableFilterChip(
                label: 'Familiar',
                selected: _filters.ageRating == 'family',
                onTap: () => _updateFilters((f) => f.copyWith(ageRating: () => 'family')),
              ),
              SelectableFilterChip(
                label: 'Adolescentes',
                selected: _filters.ageRating == 'teen',
                onTap: () => _updateFilters((f) => f.copyWith(ageRating: () => 'teen')),
              ),
              SelectableFilterChip(
                label: 'Adultos',
                selected: _filters.ageRating == 'adult',
                onTap: () => _updateFilters((f) => f.copyWith(ageRating: () => 'adult')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildFilterGroupLabel('Ordenar por'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sort in MarketplaceSortBy.values)
                SelectableFilterChip(
                  label: _sortLabel(sort),
                  selected: _filters.sortBy == sort,
                  onTap: () => _updateFilters((f) => f.copyWith(sortBy: sort)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChips() {
    return FutureBuilder<List<MarketplaceCategory>>(
      future: _categoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: SizedBox(
              height: 16,
              width: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: PcgColors.ink),
            ),
          );
        }
        if (snapshot.hasError) {
          return Text(
            'No se pudieron cargar las categorías.',
            style: PcgText.body(size: 12, color: PcgColors.primary),
          );
        }
        final categories = snapshot.data ?? const [];
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SelectableFilterChip(
              label: 'Todas',
              selected: _filters.categoryId == null,
              onTap: () => _updateFilters((f) => f.copyWith(categoryId: () => null)),
            ),
            for (final category in categories)
              SelectableFilterChip(
                label: category.label,
                selected: _filters.categoryId == category.id,
                onTap: () => _updateFilters((f) => f.copyWith(categoryId: () => category.id)),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFilterGroupLabel(String label) {
    return Text(label, style: PcgText.body(size: 12, weight: FontWeight.w700, color: PcgColors.ink.withValues(alpha: 0.7)));
  }

  String _sortLabel(MarketplaceSortBy sort) {
    switch (sort) {
      case MarketplaceSortBy.mostDownloaded:
        return 'Más descargado';
      case MarketplaceSortBy.topRated:
        return 'Mejor puntuado';
      case MarketplaceSortBy.trending:
        return 'Tendencia';
      case MarketplaceSortBy.newest:
        return 'Nuevas';
    }
  }

  Widget _buildBody() {
    if (_loadingInitial) {
      return const Center(child: CircularProgressIndicator(color: PcgColors.ink));
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 16),
              PillButton(label: 'Reintentar', onPressed: _loadInitial),
            ],
          ),
        ),
      );
    }
    if (_listings.isEmpty) {
      return Center(
        child: Text(
          'Todavía no hay colecciones publicadas en el marketplace.',
          textAlign: TextAlign.center,
          style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
        ),
      );
    }
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 0, 20, 20),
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
                  for (var i = 0; i < _listings.length; i++)
                    SizedBox(
                      width: itemWidth,
                      child: SlideIn(child: _buildListingCard(_listings[i], i)),
                    ),
                ],
              ),
              if (_loadingMore)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator(color: PcgColors.ink)),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildListingCard(MarketplaceListing listing, int index) {
    final coverColor = PcgColors.coverColors[index % PcgColors.coverColors.length];

    return GestureDetector(
      onTap: () => _openDetail(listing),
      child: Container(
        decoration: BoxDecoration(
          color: PcgColors.white,
          border: Border.all(color: PcgColors.ink, width: pcgBorderW),
          borderRadius: BorderRadius.circular(pcgCardRadius),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: PcgColors.ink, width: 2)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      listing.coverImageUrl != null
                          ? Image.network(
                              listing.coverImageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Stack(
                                fit: StackFit.expand,
                                children: [
                                  DiagonalStripes(color: coverColor),
                                  const Center(child: Text('🛍️', style: TextStyle(fontSize: 44))),
                                ],
                              ),
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                DiagonalStripes(color: coverColor),
                                const Center(child: Text('🛍️', style: TextStyle(fontSize: 44))),
                              ],
                            ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: _ListingMenuButton(
                          listing: listing,
                          onBlocked: _loadInitial,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              listing.name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PcgText.heading(size: 16, weight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'por ${listing.authorUsername}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PcgText.body(size: 12, color: PcgColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 6),
            Text(
              '⬇ ${listing.downloadsCount}  ·  ⭐ ${listing.ratingAvg.toStringAsFixed(1)}',
              style: PcgText.body(size: 12, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Menú de tres puntos ("⋮") sobre la portada de cada tarjeta: Reportar /
/// Bloquear autor, sin tener que entrar al detalle.
class _ListingMenuButton extends StatelessWidget {
  const _ListingMenuButton({required this.listing, required this.onBlocked});

  final MarketplaceListing listing;
  final VoidCallback onBlocked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: PcgColors.white,
        border: Border.all(color: PcgColors.ink, width: 2),
      ),
      child: PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.more_vert, size: 16, color: PcgColors.ink),
        tooltip: '',
        onSelected: (value) async {
          if (value == 'report') {
            await reportListingFlow(context, collectionId: listing.id);
          } else if (value == 'block') {
            final blocked = await blockAuthorFlow(
              context,
              ownerId: listing.ownerId,
              authorUsername: listing.authorUsername,
            );
            if (blocked) onBlocked();
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem(value: 'report', child: Text('Reportar')),
          PopupMenuItem(value: 'block', child: Text('Bloquear autor')),
        ],
      ),
    );
  }
}
