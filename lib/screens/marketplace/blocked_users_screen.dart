import 'package:flutter/material.dart';

import '../../services/block_service.dart';
import '../../services/marketplace_error_messages.dart';
import '../../theme.dart';

/// "Ver/deshacer bloqueos": lista los autores del marketplace que el
/// usuario actual bloqueó, con opción de desbloquear cada uno. Se llega acá
/// desde ProfileScreen — no necesita su propio `requireAuth` porque
/// ProfileScreen ya exige sesión para mostrarse.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key, this.blockService});

  /// Inyectable para tests; en la app real usa el `BlockService()` por
  /// defecto.
  final BlockService? blockService;

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final BlockService _service = widget.blockService ?? BlockService();

  Future<List<BlockedUser>>? _future;
  final Set<String> _unblocking = {};

  @override
  void initState() {
    super.initState();
    _future = _service.fetchBlockedUsersWithNames();
  }

  void _retry() {
    setState(() => _future = _service.fetchBlockedUsersWithNames());
  }

  Future<void> _unblock(BlockedUser user) async {
    setState(() => _unblocking.add(user.userId));
    try {
      await _service.unblockUser(user.userId);
      if (!mounted) return;
      final current = await _future;
      setState(() {
        _future = Future.value(current?.where((u) => u.userId != user.userId).toList() ?? const []);
        _unblocking.remove(user.userId);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _unblocking.remove(user.userId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyMarketplaceError(error))),
      );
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
              Text('Cuentas bloqueadas', style: PcgText.heading(size: 22)),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<BlockedUser>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator(color: PcgColors.ink));
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          friendlyMarketplaceError(snapshot.error!),
                          textAlign: TextAlign.center,
                          style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
                        ),
                        const SizedBox(height: 16),
                        PillButton(label: 'Reintentar', onPressed: _retry),
                      ],
                    ),
                  ),
                );
              }
              final users = snapshot.data ?? const [];
              if (users.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No has bloqueado a ningún autor.',
                      textAlign: TextAlign.center,
                      style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final user = users[index];
                  final isUnblocking = _unblocking.contains(user.userId);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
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
                              user.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PcgText.body(size: 15, weight: FontWeight.w600),
                            ),
                          ),
                          TextButton(
                            onPressed: isUnblocking ? null : () => _unblock(user),
                            child: Text(isUnblocking ? '...' : 'Desbloquear'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
