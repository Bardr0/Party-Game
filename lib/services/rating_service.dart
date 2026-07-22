import 'package:supabase_flutter/supabase_flutter.dart';

/// Envía/actualiza la calificación del usuario actual a una colección del
/// marketplace. No calcula `rating_avg`/`rating_count`: eso ya lo hace el
/// trigger `trg_recalc_rating` en Supabase, disparado por este mismo
/// insert/update.
class RatingService {
  RatingService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Upsert sobre `ratings` (PK compuesta `user_id, collection_id`): si el
  /// usuario ya había calificado esta colección, actualiza esa fila en vez
  /// de crear una duplicada.
  Future<void> upsertRating({
    required String collectionId,
    required int score,
    String? review,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede calificar.');
    }

    await _client.from('ratings').upsert(
      {
        'user_id': userId,
        'collection_id': collectionId,
        'score': score,
        'review': review,
      },
      onConflict: 'user_id,collection_id',
    );
  }
}
