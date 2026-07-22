import 'package:supabase_flutter/supabase_flutter.dart';

/// Un autor bloqueado, con su username ya resuelto (vía
/// `public.get_profile_usernames`) para mostrar en BlockedUsersScreen.
class BlockedUser {
  BlockedUser({required this.userId, required this.username});

  final String userId;
  final String username;
}

/// "Bloquear autor": una vez bloqueado, sus colecciones dejan de aparecer en
/// el listado de MarketplaceScreen para quien bloqueó (ver
/// `MarketplaceService.fetchApprovedCollections`'s `excludeOwnerIds`) — sin
/// que un admin tenga que intervenir, y sin afectar a nadie más.
class BlockService {
  BlockService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Solo los ids (rápido, para filtrar la query del marketplace). Devuelve
  /// vacío si no hay sesión, en vez de fallar — sin sesión simplemente no
  /// hay nada que excluir.
  Future<Set<String>> fetchBlockedUserIds() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const {};
    final rows = await _client.from('blocked_users').select('blocked_id').eq('blocker_id', userId);
    return rows.map((row) => row['blocked_id'] as String).toSet();
  }

  /// Con username resuelto, para BlockedUsersScreen ("ver/deshacer bloqueos").
  Future<List<BlockedUser>> fetchBlockedUsersWithNames() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se pueden ver los bloqueos.');
    }

    final rows = await _client.from('blocked_users').select('blocked_id').eq('blocker_id', userId);
    final blockedIds = rows.map((row) => row['blocked_id'] as String).toList();
    if (blockedIds.isEmpty) return const [];

    final profileRows = await _client.rpc('get_profile_usernames', params: {'p_ids': blockedIds});
    final usernameById = <String, String>{
      for (final row in (profileRows as List))
        row['id'] as String: (row['username'] as String?) ?? '(sin nombre)',
    };

    return blockedIds
        .map((id) => BlockedUser(userId: id, username: usernameById[id] ?? '(desconocido)'))
        .toList();
  }

  Future<void> blockUser(String userIdToBlock) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede bloquear.');
    }
    await _client.from('blocked_users').upsert(
      {'blocker_id': userId, 'blocked_id': userIdToBlock},
      onConflict: 'blocker_id,blocked_id',
    );
  }

  Future<void> unblockUser(String userIdToUnblock) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede deshacer el bloqueo.');
    }
    await _client.from('blocked_users').delete().eq('blocker_id', userId).eq('blocked_id', userIdToUnblock);
  }
}
