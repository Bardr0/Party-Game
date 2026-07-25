import 'dart:math' as math;
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';

/// Bucket de Supabase Storage donde viven las portadas de las colecciones
/// publicadas al marketplace (público de solo lectura; ver policies de
/// storage.objects creadas aparte).
const String collectionCoversBucket = 'collection-covers';

/// Cuántas colecciones se traen por página en [MarketplaceService.fetchMarketplacePage].
const int marketplacePageSize = 20;

/// Una colección `approved` del marketplace, ya con el username del autor
/// resuelto (ver `public.get_profile_usernames`), lista para mostrar en
/// MarketplaceScreen/MarketplaceDetailScreen.
class MarketplaceListing {
  MarketplaceListing({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.authorUsername,
    required this.downloadsCount,
    required this.ratingAvg,
    required this.createdAt,
    this.coverImageUrl,
  });

  final String id;
  final String name;
  final String description;
  final String ownerId;
  final String authorUsername;
  final String? coverImageUrl;
  final int downloadsCount;
  final double ratingAvg;
  final DateTime createdAt;
}

/// Una carta de `marketplace_cards`, todavía con su id de servidor (no un id
/// local) — se remapea a [PackCard] recién al descargar (ver
/// `GameShell._addDownloadedPack`).
class MarketplaceCardData {
  MarketplaceCardData({
    required this.id,
    required this.text,
    required this.type,
    required this.mode,
    required this.slots,
    required this.isRuleCancellation,
    this.cancelsCardId,
  });

  final String id;
  final String text;
  final String type;
  final String mode;
  final int slots;
  final bool isRuleCancellation;
  final String? cancelsCardId;
}

/// Una fila de `categories` (catálogo fijo, sembrado por migración), para
/// mostrar el selector obligatorio de categoría antes de publicar.
class MarketplaceCategory {
  MarketplaceCategory({required this.id, required this.slug, required this.label});

  final int id;
  final String slug;
  final String label;
}

/// Criterios de orden disponibles en el filtro "Ordenar por" del
/// marketplace. Cada uno se traduce a una columna/RPC distinta cuando se
/// conecten los filtros a las queries reales:
///  - [mostDownloaded] -> `downloads_count desc`
///  - [topRated] -> `bayes_score desc` (score bayesiano, no `rating_avg`
///    crudo: evita que una colección con una sola reseña de 5 estrellas le
///    gane a una con cientos de reseñas de 4.8 — ver la migración de
///    `bayes_score`)
///  - [trending] -> RPC `get_trending_collections` (descargas de los
///    últimos N días)
///  - [newest] -> `created_at desc` (el orden por defecto de siempre)
enum MarketplaceSortBy { mostDownloaded, topRated, trending, newest }

/// Estado de los filtros del marketplace (idioma, categoría, clasificación
/// de edad, orden), pensado para viajar limpio entre la UI
/// (`MarketplaceScreen`) y la capa de datos
/// ([MarketplaceService.fetchMarketplacePage]).
///
/// `language`/`categoryId`/`ageRating` en `null` significan "todas" (sin
/// filtrar por ese campo). Los tres son de single-selección a propósito, no
/// listas de valores: cada uno tiene pocas opciones (2 a 8) y no hay un caso
/// de uso real para combinar varios valores del mismo campo a la vez (ej.
/// "es Y en" simultáneamente) — una sola condición de igualdad por campo es
/// más simple de traducir a la query (`.eq(...)` en vez de `.in_(...)` con
/// arrays) y la UI resulta menos ambigua (un solo chip resaltado por grupo).
class MarketplaceFilters {
  const MarketplaceFilters({
    this.language,
    this.categoryId,
    this.ageRating,
    this.sortBy = MarketplaceSortBy.newest,
  });

  final String? language;
  final int? categoryId;
  final String? ageRating;
  final MarketplaceSortBy sortBy;

  /// Cada campo nullable recibe un callback (`() => valor`) en vez de un
  /// valor plano, para poder distinguir "no tocar este campo" (se omite el
  /// parámetro) de "limpiarlo a null / Todas" (se pasa `() => null`) — un
  /// `copyWith` con parámetros nullable planos no puede expresar esto último.
  MarketplaceFilters copyWith({
    String? Function()? language,
    int? Function()? categoryId,
    String? Function()? ageRating,
    MarketplaceSortBy? sortBy,
  }) {
    return MarketplaceFilters(
      language: language != null ? language() : this.language,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      ageRating: ageRating != null ? ageRating() : this.ageRating,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

/// Token opaco de paginación devuelto por [MarketplaceService.fetchMarketplacePage]
/// en [MarketplacePage.nextPageToken]: el llamador solo lo guarda y lo pasa
/// de vuelta para pedir la siguiente página, sin necesitar saber qué
/// estrategia de paginación usa por dentro.
///
/// Hay dos variantes, según `MarketplaceFilters.sortBy`:
///  - Para `mostDownloaded`/`topRated`/`newest`: cursor keyset (valor de la
///    columna de orden activa + `id` de desempate de la última fila vista),
///    igual que el cursor `created_at`/`id` que ya se usaba antes de tener
///    filtros.
///  - Para `trending`: un offset acumulado, porque `recent_downloads` es un
///    valor calculado en el momento por el RPC `get_trending_collections`
///    sobre una ventana de tiempo relativa a "ahora" — no es una columna
///    estable de la tabla, así que no se puede hacer keyset pagination sobre
///    él (dos llamadas al RPC en instantes distintos pueden reordenar filas
///    con el mismo `recent_downloads` de forma diferente). Offset paga con
///    un desfase teórico si hay inserciones entre páginas, pero es aceptable
///    acá: es exactamente el mismo trade-off que ya se aceptó al diseñar
///    `get_trending_collections` en su momento, y "Tendencia" no es una
///    fuente de verdad estable por naturaleza.
class MarketplacePageToken {
  const MarketplacePageToken._cursor(this._cursorSortValue, this._cursorId) : _offset = null;
  const MarketplacePageToken._offset(this._offset)
      : _cursorSortValue = null,
        _cursorId = null;

  final Object? _cursorSortValue;
  final String? _cursorId;
  final int? _offset;
}

/// Resultado de una página del marketplace.
class MarketplacePage {
  const MarketplacePage({
    required this.listings,
    required this.nextPageToken,
    required this.hasMore,
  });

  final List<MarketplaceListing> listings;

  /// `null` cuando [hasMore] es `false` (no hay nada más que pedir).
  final MarketplacePageToken? nextPageToken;
  final bool hasMore;

  static const empty = MarketplacePage(listings: [], nextPageToken: null, hasMore: false);
}

/// Una colección del marketplace con todas sus cartas ya resueltas (una sola
/// query, ver [MarketplaceService.fetchCollectionDetail]), lista para
/// convertir al modelo local `CollectionPack`/`PackCard`.
class MarketplaceCollectionDetail {
  MarketplaceCollectionDetail({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.cards,
    required this.categoryId,
    required this.language,
    required this.ratingAvg,
    this.coverImageUrl,
  });

  final String id;
  final String name;
  final String description;

  /// Dueño real de la fila remota — se propaga a
  /// `CollectionPack.marketplaceOwnerId` al descargar (ver
  /// `GameShell._addDownloadedPack`), para no ofrecer calificar ni mostrar
  /// el botón de borrar del marketplace sobre una colección que no es de
  /// otra persona.
  final String ownerId;
  final String? coverImageUrl;
  final List<MarketplaceCardData> cards;

  /// Se propagan al `CollectionPack` local al descargar (ver
  /// `GameShell._addDownloadedPack`), para que el filtro de
  /// categoría/idioma de `CollectionsScreen` y el badge informativo de
  /// rating funcionen también sobre colecciones descargadas.
  final int? categoryId;
  final String language;
  final double ratingAvg;
}

/// Publica colecciones locales al marketplace de Supabase, y permite listar
/// las ya aprobadas (MarketplaceScreen).
///
/// NOTA sobre el esquema: los nombres de columna de abajo
/// (`marketplace_collections`: owner_id, name, description, cover_image_url,
/// language, category_id, age_rating, status, downloads_count, rating_avg,
/// created_at; `marketplace_cards`: collection_id, text, type, mode, slots,
/// is_rule_cancellation, cancels_card_id) son los que se especificaron al
/// pedir estas funciones, y confirmados contra el esquema real vía
/// `supabase db query --linked`. Si el esquema cambia, ajustar acá.
class MarketplaceService {
  MarketplaceService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  final math.Random _random = math.Random.secure();

  /// Trae una página de colecciones `approved` de acuerdo a [filters]
  /// (idioma/categoría/edad/orden — ver [MarketplaceFilters]).
  ///
  /// `status = 'approved'` NUNCA se quita del WHERE, sin importar qué otros
  /// filtros estén activos (se combinan todos con AND, nunca reemplazan esa
  /// condición base).
  ///
  /// [filters.sortBy] decide la estrategia de paginación por dentro:
  ///  - `mostDownloaded`/`topRated`/`newest`: query normal a
  ///    `marketplace_collections` con paginación por cursor (keyset) sobre
  ///    la columna de orden activa + `id` como desempate (ver
  ///    [_fetchSortedPage]).
  ///  - `trending`: RPC `get_trending_collections` con paginación por
  ///    OFFSET, manejada aparte porque el orden depende de un valor
  ///    calculado en el momento (`recent_downloads`), no de una columna
  ///    estable (ver [_fetchTrendingPage] y [MarketplacePageToken]).
  ///
  /// Para la primera página, pasar `pageToken: null`. Para pedir la
  /// siguiente, pasar el `nextPageToken` de la página anterior — es opaco:
  /// el llamador no necesita saber si por dentro es un cursor o un offset.
  ///
  /// [excludeOwnerIds] (autores bloqueados, ver `BlockService`) se aplica EN
  /// la misma query/RPC, no filtrando la lista después de traerla — filtrar
  /// después rompería el invariante `hasMore = rows.length == limit` que usa
  /// `MarketplaceScreen` para decidir si sigue habiendo más páginas.
  Future<MarketplacePage> fetchMarketplacePage({
    required MarketplaceFilters filters,
    MarketplacePageToken? pageToken,
    int limit = marketplacePageSize,
    Set<String> excludeOwnerIds = const {},
  }) {
    if (filters.sortBy == MarketplaceSortBy.trending) {
      return _fetchTrendingPage(
        filters: filters,
        pageToken: pageToken,
        limit: limit,
        excludeOwnerIds: excludeOwnerIds,
      );
    }
    return _fetchSortedPage(
      filters: filters,
      pageToken: pageToken,
      limit: limit,
      excludeOwnerIds: excludeOwnerIds,
    );
  }

  /// Columna de orden real detrás de cada [MarketplaceSortBy] no-`trending`.
  String _sortColumnFor(MarketplaceSortBy sortBy) {
    switch (sortBy) {
      case MarketplaceSortBy.mostDownloaded:
        return 'downloads_count';
      case MarketplaceSortBy.topRated:
        return 'bayes_score';
      case MarketplaceSortBy.newest:
        return 'created_at';
      case MarketplaceSortBy.trending:
        // fetchMarketplacePage desvía `trending` a _fetchTrendingPage antes
        // de llegar acá — nunca debería invocarse con este valor.
        throw StateError('trending no usa _sortColumnFor/_fetchSortedPage');
    }
  }

  Future<MarketplacePage> _fetchSortedPage({
    required MarketplaceFilters filters,
    required MarketplacePageToken? pageToken,
    required int limit,
    required Set<String> excludeOwnerIds,
  }) async {
    final sortColumn = _sortColumnFor(filters.sortBy);

    var query = _client
        .from('marketplace_collections')
        .select(
          'id, name, description, cover_image_url, owner_id, '
          'downloads_count, rating_avg, bayes_score, created_at',
        )
        .eq('status', 'approved');

    if (filters.language != null) query = query.eq('language', filters.language!);
    if (filters.categoryId != null) query = query.eq('category_id', filters.categoryId!);
    if (filters.ageRating != null) query = query.eq('age_rating', filters.ageRating!);
    if (excludeOwnerIds.isNotEmpty) {
      query = query.not('owner_id', 'in', '(${excludeOwnerIds.join(',')})');
    }

    if (pageToken != null) {
      final cursorValue = pageToken._cursorSortValue;
      final cursorId = pageToken._cursorId;
      query = query.or(
        '$sortColumn.lt.$cursorValue,and($sortColumn.eq.$cursorValue,id.lt.$cursorId)',
      );
    }

    final rows = await query
        .order(sortColumn, ascending: false)
        .order('id', ascending: false)
        .range(0, limit - 1);

    if (rows.isEmpty) return MarketplacePage.empty;

    final listings = await _toListings(rows);
    final lastRow = rows.last;
    final nextToken = MarketplacePageToken._cursor(lastRow[sortColumn], lastRow['id'] as String);

    return MarketplacePage(
      listings: listings,
      nextPageToken: nextToken,
      hasMore: rows.length == limit,
    );
  }

  /// "Tendencia": RPC `get_trending_collections`, paginado por OFFSET (ver
  /// doc de [MarketplacePageToken] sobre por qué este caso no puede usar
  /// keyset pagination como los otros tres).
  Future<MarketplacePage> _fetchTrendingPage({
    required MarketplaceFilters filters,
    required MarketplacePageToken? pageToken,
    required int limit,
    required Set<String> excludeOwnerIds,
  }) async {
    final offset = pageToken?._offset ?? 0;

    final rows = (await _client.rpc('get_trending_collections', params: {
      'days_back': 7,
      'page_limit': limit,
      'page_offset': offset,
      'p_language': filters.language,
      'p_category_id': filters.categoryId,
      'p_age_rating': filters.ageRating,
      'p_exclude_owner_ids': excludeOwnerIds.isEmpty ? null : excludeOwnerIds.toList(),
    }) as List)
        .cast<Map<String, dynamic>>();

    if (rows.isEmpty) return MarketplacePage.empty;

    final listings = await _toListings(rows);
    final nextOffset = offset + rows.length;

    return MarketplacePage(
      listings: listings,
      nextPageToken: MarketplacePageToken._offset(nextOffset),
      hasMore: rows.length == limit,
    );
  }

  /// Comparte la conversión fila-cruda -> [MarketplaceListing] entre
  /// [_fetchSortedPage] y [_fetchTrendingPage]: ambas seleccionan las mismas
  /// columnas (`get_trending_collections` las agrega explícitamente además
  /// de `recent_downloads`, que acá simplemente se ignora).
  Future<List<MarketplaceListing>> _toListings(List<Map<String, dynamic>> rows) async {
    final ownerIds = rows.map((row) => row['owner_id'] as String).toSet().toList();
    final usernameById = await _fetchUsernames(ownerIds);

    return rows.map((row) {
      final ownerId = row['owner_id'] as String;
      return MarketplaceListing(
        id: row['id'] as String,
        name: (row['name'] as String?) ?? '',
        description: (row['description'] as String?) ?? '',
        coverImageUrl: row['cover_image_url'] as String?,
        ownerId: ownerId,
        authorUsername: usernameById[ownerId] ?? '(desconocido)',
        downloadsCount: (row['downloads_count'] as int?) ?? 0,
        ratingAvg: (row['rating_avg'] as num?)?.toDouble() ?? 0.0,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
    }).toList();
  }

  Future<Map<String, String>> _fetchUsernames(List<String> ownerIds) async {
    if (ownerIds.isEmpty) return const {};
    final rows = await _client.rpc('get_profile_usernames', params: {'p_ids': ownerIds});
    return {
      for (final row in (rows as List))
        row['id'] as String: (row['username'] as String?) ?? '(sin nombre)',
    };
  }

  /// Trae la colección [collectionId] completa con todas sus cartas en una
  /// sola query (embedding de Postgrest vía la FK
  /// `marketplace_cards_collection_id_fkey`, confirmada contra el esquema
  /// real), para evitar N+1. No incluye el username del autor porque
  /// [MarketplaceDetailScreen] ya lo tiene desde el [MarketplaceListing] con
  /// el que se abrió.
  Future<MarketplaceCollectionDetail> fetchCollectionDetail(String collectionId) async {
    final row = await _client
        .from('marketplace_collections')
        .select(
          'id, name, description, owner_id, cover_image_url, category_id, language, rating_avg, '
          'marketplace_cards(id, text, type, mode, slots, is_rule_cancellation, cancels_card_id)',
        )
        .eq('id', collectionId)
        .single();

    final cardRows = (row['marketplace_cards'] as List).cast<Map<String, dynamic>>();

    return MarketplaceCollectionDetail(
      id: row['id'] as String,
      name: (row['name'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      ownerId: row['owner_id'] as String,
      coverImageUrl: row['cover_image_url'] as String?,
      categoryId: row['category_id'] as int?,
      language: (row['language'] as String?) ?? 'es',
      ratingAvg: (row['rating_avg'] as num?)?.toDouble() ?? 0.0,
      cards: cardRows.map((cardRow) {
        return MarketplaceCardData(
          id: cardRow['id'] as String,
          text: (cardRow['text'] as String?) ?? '',
          type: (cardRow['type'] as String?) ?? 'general',
          mode: (cardRow['mode'] as String?) ?? 'nunca',
          slots: (cardRow['slots'] as int?) ?? 2,
          isRuleCancellation: (cardRow['is_rule_cancellation'] as bool?) ?? false,
          cancelsCardId: cardRow['cancels_card_id'] as String?,
        );
      }).toList(),
    );
  }

  /// Trae el catálogo completo de `categories` (fijo, sembrado por
  /// migración), ordenado por `label`, para el selector obligatorio de
  /// categoría en el flujo de publicación.
  Future<List<MarketplaceCategory>> fetchCategories() async {
    final rows = await _client.from('categories').select('id, slug, label').order('label');
    return rows
        .map((row) => MarketplaceCategory(
              id: row['id'] as int,
              slug: row['slug'] as String,
              label: row['label'] as String,
            ))
        .toList();
  }

  /// Invoca el Edge Function `record_download` para [collectionId]. Se llama
  /// después de que la descarga local ya se completó con éxito — un fallo
  /// acá NUNCA debe revertir esa descarga; el llamador (MarketplaceDetailScreen)
  /// lo trata como best-effort (fire-and-forget) y no propaga el error al
  /// usuario, solo lo registra.
  Future<void> recordDownload(String collectionId) async {
    await _client.functions.invoke('record_download', body: {'collection_id': collectionId});
  }

  /// Publica [pack] al marketplace con `status = 'approved'`: queda visible
  /// de inmediato en el marketplace, sin revisión previa. La moderación acá
  /// es reactiva, no preventiva: `ModerationScreen` deja ver las
  /// colecciones con más reportes abiertos para que un admin decida si hay
  /// que rechazarlas después de publicadas (ver `ModerationService`).
  ///
  /// Requiere sesión activa — se espera que el llamador ya haya pasado por
  /// `requireAuth` antes de invocar esto. Requiere también que [pack] tenga
  /// al menos una carta activa (falla rápido si no, antes de tocar red).
  ///
  /// [categoryId], [language] y [ageRating] son obligatorios y vienen del
  /// selector en `PackDetailScreen` — ya no hay valores fijos/null acá
  /// (`age_rating` en particular no debe asumirse: el usuario es quien sabe
  /// si su colección tiene contenido para adultos).
  ///
  /// Los ids que genera Supabase para la colección y las cartas NO son los
  /// mismos que los ids locales de [CollectionPack]/[PackCard]: se generan
  /// uuids nuevos acá mismo (client-side, antes de insertar) para poder
  /// remapear `cancelsCardId` -> `cancels_card_id` en un solo insert, sin
  /// depender del orden de las filas devueltas por Postgrest.
  ///
  /// Devuelve el `id` de la fila creada en `marketplace_collections`, para
  /// que el llamador lo guarde en `CollectionPack.marketplaceCollectionId`
  /// y así evitar publicar la misma colección local dos veces (ver
  /// `PackDetailScreen`/`GameShell._onCollectionPublished`).
  Future<String> publishCollection(
    CollectionPack pack, {
    required int categoryId,
    required String language,
    required String ageRating,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede publicar.');
    }

    final activeCards = pack.cards.where((c) => c.active).toList();
    if (activeCards.isEmpty) {
      throw StateError('La colección no tiene cartas activas para publicar.');
    }

    final collectionId = _uuidV4();
    final coverPath = '$userId/$collectionId.jpg';

    // Si la subida falla, no se inserta nada todavía: no queda ningún
    // rastro huérfano que limpiar (ver punto 7 del pedido).
    String? coverImageUrl;
    if (pack.coverImageBytes != null) {
      coverImageUrl = await _uploadCover(path: coverPath, bytes: pack.coverImageBytes!);
    }

    try {
      await _client.from('marketplace_collections').insert({
        'id': collectionId,
        'owner_id': userId,
        'name': pack.name,
        'description': pack.description,
        'cover_image_url': coverImageUrl,
        'language': language,
        'category_id': categoryId,
        'age_rating': ageRating,
        // Auto-aprobada: moderación reactiva por reportes, no revisión
        // previa (ver doc de este método).
        'status': 'approved',
      });
    } catch (error) {
      if (coverImageUrl != null) await _safeRemoveCover(coverPath);
      rethrow;
    }

    final localToServerCardId = <String, String>{
      for (final card in activeCards) card.id: _uuidV4(),
    };

    final cardRows = activeCards.map((card) {
      return {
        'id': localToServerCardId[card.id],
        'collection_id': collectionId,
        'text': card.text,
        'type': card.type == CardType.players ? 'players' : 'general',
        'mode': card.mode == CardMode.probable ? 'probable' : 'nunca',
        'slots': card.slots,
        'is_rule_cancellation': card.isRuleCancellation,
        'cancels_card_id':
            card.cancelsCardId != null ? localToServerCardId[card.cancelsCardId] : null,
      };
    }).toList();

    try {
      await _client.from('marketplace_cards').insert(cardRows);
    } catch (error) {
      // Colección insertada sin ninguna carta es peor que no publicar nada:
      // se revierte por completo y se relanza el error original.
      await _safeDeleteCollection(collectionId);
      if (coverImageUrl != null) await _safeRemoveCover(coverPath);
      rethrow;
    }

    return collectionId;
  }

  /// Borra [collectionId] del marketplace por completo (fila de
  /// `marketplace_collections` + cascada a `marketplace_cards`/`downloads`/
  /// `ratings`; los `reports` que la referenciaban quedan con
  /// `collection_id = null` en vez de borrarse, para preservar evidencia de
  /// moderación). Solo el dueño puede hacerlo — lo aplica la policy RLS
  /// "owner delete own" de `marketplace_collections`; si [collectionId] no
  /// pertenece al usuario actual, Postgrest no borra ninguna fila (no
  /// lanza error, pero tampoco hace nada).
  ///
  /// No borra la portada de Storage (best-effort no crítico, mismo criterio
  /// que otras limpiezas menores de esta clase): un archivo huérfano ahí no
  /// afecta a nadie.
  ///
  /// El llamador (`PackDetailScreen`) es responsable de limpiar
  /// `CollectionPack.marketplaceCollectionId`/`marketplaceOwnerId` en el
  /// estado local después de que esto confirme sin error (ver
  /// `CollectionPack.unpublishFromMarketplace`).
  Future<void> deleteCollection(String collectionId) {
    return _client.from('marketplace_collections').delete().eq('id', collectionId);
  }

  Future<String> _uploadCover({required String path, required Uint8List bytes}) async {
    await _client.storage.from(collectionCoversBucket).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return _client.storage.from(collectionCoversBucket).getPublicUrl(path);
  }

  Future<void> _safeRemoveCover(String path) async {
    try {
      await _client.storage.from(collectionCoversBucket).remove([path]);
    } catch (_) {
      // Best-effort: si falla la limpieza, no debe ocultar el error original.
    }
  }

  Future<void> _safeDeleteCollection(String collectionId) async {
    try {
      await _client.from('marketplace_collections').delete().eq('id', collectionId);
    } catch (_) {
      // Best-effort, mismo motivo que _safeRemoveCover.
    }
  }

  String _uuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40; // versión 4
    bytes[8] = (bytes[8] & 0x3F) | 0x80; // variante RFC 4122
    String hex(int start, int end) =>
        bytes.sublist(start, end).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
