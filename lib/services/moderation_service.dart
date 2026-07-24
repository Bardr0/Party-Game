import 'package:supabase_flutter/supabase_flutter.dart';

/// Colección `pending` del marketplace lista para revisar, con los datos ya
/// resueltos (autor, cartas) para no tener que hacer joins en la UI.
class PendingCollection {
  PendingCollection({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.authorUsername,
    required this.cards,
    this.coverImageUrl,
  });

  final String id;
  final String name;
  final String description;
  final String ownerId;
  final String authorUsername;
  final String? coverImageUrl;
  final List<PendingCard> cards;
}

class PendingCard {
  PendingCard({required this.text, required this.type, required this.isRuleCancellation});

  final String text;
  final String type;
  final bool isRuleCancellation;
}

/// Colección `approved` (ya visible en el marketplace, moderación reactiva
/// — ver `MarketplaceService.publishCollection`) con al menos un reporte
/// `open`, para la vista "Más reportadas" de moderación.
class ReportedCollection {
  ReportedCollection({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.authorUsername,
    required this.reasons,
  });

  final String id;
  final String name;
  final String ownerId;
  final String authorUsername;

  /// Un motivo por cada reporte `open` (se repite si varias personas
  /// reportaron por el mismo motivo) — `reasons.length` es la cantidad de
  /// reportes abiertos.
  final List<String> reasons;

  int get openReportCount => reasons.length;
}

/// Acceso a datos para la pantalla de moderación
/// (lib/screens/admin/moderation_screen.dart), sin punto de entrada visible
/// en la navegación normal de la app.
///
/// NOTA sobre el esquema: asume una columna `profiles.is_admin` (boolean) que
/// no formaba parte del esquema original de `profiles` que se definió antes
/// — si todavía no existe, hay que agregarla en Supabase antes de que esto
/// funcione. Los nombres de columna de `marketplace_collections` /
/// `marketplace_cards` son los mismos que se usaron en MarketplaceService.
class ModerationService {
  ModerationService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// `true` solo si hay sesión y `profiles.is_admin` de ese usuario es
  /// `true`. Cualquier error (sin sesión, columna inexistente, fila
  /// faltante, RLS) se trata como "no admin" — falla cerrado, nunca abierto.
  Future<bool> isCurrentUserAdmin() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;
    try {
      final row = await _client.from('profiles').select('is_admin').eq('id', userId).single();
      return row['is_admin'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Trae todas las colecciones `pending`, con el username del autor y sus
  /// cartas ya resueltos. Depende de la policy de RLS de admin ya
  /// configurada para poder leer filas de `marketplace_collections` /
  /// `marketplace_cards` / `profiles` que no son del usuario actual.
  Future<List<PendingCollection>> fetchPendingCollections() async {
    final collectionRows = await _client
        .from('marketplace_collections')
        .select()
        .eq('status', 'pending')
        .order('created_at');

    if (collectionRows.isEmpty) return const [];

    final ownerIds = collectionRows.map((row) => row['owner_id'] as String).toSet().toList();
    final collectionIds = collectionRows.map((row) => row['id'] as String).toList();

    final profileRows = await _client.from('profiles').select('id, username').inFilter('id', ownerIds);
    final usernameById = <String, String>{
      for (final row in profileRows) row['id'] as String: (row['username'] as String?) ?? '(sin nombre)',
    };

    final cardRows =
        await _client.from('marketplace_cards').select().inFilter('collection_id', collectionIds);
    final cardsByCollectionId = <String, List<PendingCard>>{};
    for (final row in cardRows) {
      final collectionId = row['collection_id'] as String;
      cardsByCollectionId.putIfAbsent(collectionId, () => []).add(
            PendingCard(
              text: (row['text'] as String?) ?? '',
              type: (row['type'] as String?) ?? 'general',
              isRuleCancellation: (row['is_rule_cancellation'] as bool?) ?? false,
            ),
          );
    }

    return collectionRows.map((row) {
      final id = row['id'] as String;
      final ownerId = row['owner_id'] as String;
      return PendingCollection(
        id: id,
        name: (row['name'] as String?) ?? '',
        description: (row['description'] as String?) ?? '',
        ownerId: ownerId,
        authorUsername: usernameById[ownerId] ?? '(desconocido)',
        coverImageUrl: row['cover_image_url'] as String?,
        cards: cardsByCollectionId[id] ?? const [],
      );
    }).toList();
  }

  Future<void> approve(String collectionId) {
    return _client.from('marketplace_collections').update({'status': 'approved'}).eq('id', collectionId);
  }

  /// Rechaza la colección (deja de aparecer en el marketplace, ya que
  /// `MarketplaceScreen` solo lista `status = 'approved'`) y cierra de paso
  /// sus reportes `open` — ya no tiene sentido dejarlos pendientes de
  /// revisión si la colección que reportaban ya no está publicada.
  Future<void> reject(String collectionId) async {
    await _client.from('marketplace_collections').update({'status': 'rejected'}).eq('id', collectionId);
    await _client
        .from('reports')
        .update({'status': 'dismissed'})
        .eq('collection_id', collectionId)
        .eq('status', 'open');
  }

  /// Descarta los reportes `open` de una colección SIN rechazarla — para
  /// cuando el admin revisa los reportes y decide que la colección está
  /// bien (reportes infundados, mal uso del botón de reportar, etc.).
  Future<void> dismissReports(String collectionId) {
    return _client
        .from('reports')
        .update({'status': 'dismissed'})
        .eq('collection_id', collectionId)
        .eq('status', 'open');
  }

  /// Trae las colecciones `approved` con al menos un reporte `open`,
  /// ordenadas por cantidad de reportes descendente — el punto de entrada
  /// principal de la moderación reactiva (ver doc de la clase): en vez de
  /// revisar todo antes de publicar, se revisa lo que la comunidad marcó
  /// como problemático después de publicado.
  Future<List<ReportedCollection>> fetchMostReportedCollections() async {
    final reportRows = await _client
        .from('reports')
        .select('collection_id, reason')
        .eq('status', 'open')
        .not('collection_id', 'is', null);

    if (reportRows.isEmpty) return const [];

    final reasonsByCollectionId = <String, List<String>>{};
    for (final row in reportRows) {
      final collectionId = row['collection_id'] as String?;
      if (collectionId == null) continue;
      reasonsByCollectionId.putIfAbsent(collectionId, () => []).add((row['reason'] as String?) ?? '(sin motivo)');
    }
    if (reasonsByCollectionId.isEmpty) return const [];

    final collectionIds = reasonsByCollectionId.keys.toList();
    final collectionRows = await _client
        .from('marketplace_collections')
        .select('id, name, owner_id')
        .inFilter('id', collectionIds);

    final ownerIds = collectionRows.map((row) => row['owner_id'] as String).toSet().toList();
    final profileRows = ownerIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await _client.from('profiles').select('id, username').inFilter('id', ownerIds);
    final usernameById = <String, String>{
      for (final row in profileRows) row['id'] as String: (row['username'] as String?) ?? '(sin nombre)',
    };

    final result = collectionRows.map((row) {
      final id = row['id'] as String;
      final ownerId = row['owner_id'] as String;
      return ReportedCollection(
        id: id,
        name: (row['name'] as String?) ?? '',
        ownerId: ownerId,
        authorUsername: usernameById[ownerId] ?? '(desconocido)',
        reasons: reasonsByCollectionId[id] ?? const [],
      );
    }).toList();

    result.sort((a, b) => b.openReportCount.compareTo(a.openReportCount));
    return result;
  }
}
