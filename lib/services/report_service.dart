import 'package:supabase_flutter/supabase_flutter.dart';

/// Reportar contenido del marketplace (requisito de la política de UGC de
/// Google Play). Insert directo — la RLS de `reports` (`reporter_id =
/// auth.uid()`) ya permite esto sin necesitar una función intermedia.
class ReportService {
  ReportService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> reportCollection({
    required String collectionId,
    required String reason,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede reportar.');
    }

    await _client.from('reports').insert({
      'reporter_id': userId,
      'collection_id': collectionId,
      'reason': reason,
    });
  }
}
