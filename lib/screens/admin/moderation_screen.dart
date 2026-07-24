import 'package:flutter/material.dart';

import '../../services/moderation_service.dart';

/// Herramienta interna de moderación: la sección principal ahora es
/// "Más reportadas" (moderación reactiva — las colecciones se publican
/// automáticamente en `approved`, ver `MarketplaceService.publishCollection`,
/// así que la revisión pasa a ser sobre lo que la comunidad ya reportó, no
/// sobre lo que espera aprobación previa). La sección "Pendientes" se deja
/// abajo por compatibilidad, aunque en el flujo normal debería quedar
/// siempre vacía.
///
/// A propósito, NO usa PcgColors/PillButton/el theme "punchy" del resto de
/// la app ni tiene ningún pulido visual — es una herramienta de uso interno,
/// no algo que vea el usuario final.
///
/// Sin punto de entrada visible en la navegación normal (ningún botón/ícono
/// en ninguna pantalla apunta acá): requiere `profiles.is_admin = true` del
/// usuario logueado, verificado dentro de esta misma pantalla (si no es
/// admin, se muestra "Acceso denegado" en vez del contenido). Para entrar
/// durante pruebas, empújala a mano desde código de debug, por ejemplo:
///
///   Navigator.of(context).push(
///     MaterialPageRoute(builder: (_) => const ModerationScreen()),
///   );
///
/// (pégalo temporalmente en el onPressed de cualquier botón, o en initState
/// de GameShell, y quítalo después de probar).
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key, this.moderationService});

  /// Inyectable para tests; en la app real usa el `ModerationService()` por
  /// defecto.
  final ModerationService? moderationService;

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  late final ModerationService _service = widget.moderationService ?? ModerationService();

  bool _checkingAccess = true;
  bool _isAdmin = false;
  bool _loadingCollections = false;
  String? _errorMessage;
  List<PendingCollection> _collections = const [];
  final Set<String> _processingIds = {};

  bool _loadingReported = false;
  String? _reportedErrorMessage;
  List<ReportedCollection> _reportedCollections = const [];
  final Set<String> _processingReportedIds = {};

  @override
  void initState() {
    super.initState();
    _checkAccessAndLoad();
  }

  Future<void> _checkAccessAndLoad() async {
    final isAdmin = await _service.isCurrentUserAdmin();
    if (!mounted) return;
    setState(() {
      _isAdmin = isAdmin;
      _checkingAccess = false;
    });
    if (isAdmin) {
      await Future.wait([_loadCollections(), _loadReportedCollections()]);
    }
  }

  Future<void> _loadCollections() async {
    setState(() {
      _loadingCollections = true;
      _errorMessage = null;
    });
    try {
      final collections = await _service.fetchPendingCollections();
      if (!mounted) return;
      setState(() {
        _collections = collections;
        _loadingCollections = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error al cargar colecciones pendientes: $error';
        _loadingCollections = false;
      });
    }
  }

  Future<void> _loadReportedCollections() async {
    setState(() {
      _loadingReported = true;
      _reportedErrorMessage = null;
    });
    try {
      final collections = await _service.fetchMostReportedCollections();
      if (!mounted) return;
      setState(() {
        _reportedCollections = collections;
        _loadingReported = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _reportedErrorMessage = 'Error al cargar colecciones reportadas: $error';
        _loadingReported = false;
      });
    }
  }

  Future<void> _resolve(PendingCollection collection, {required bool approve}) async {
    setState(() => _processingIds.add(collection.id));
    try {
      if (approve) {
        await _service.approve(collection.id);
      } else {
        await _service.reject(collection.id);
      }
      if (!mounted) return;
      setState(() {
        _collections = _collections.where((c) => c.id != collection.id).toList();
        _processingIds.remove(collection.id);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _processingIds.remove(collection.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $error')),
      );
    }
  }

  Future<void> _resolveReported(ReportedCollection collection, {required bool reject}) async {
    setState(() => _processingReportedIds.add(collection.id));
    try {
      if (reject) {
        await _service.reject(collection.id);
      } else {
        await _service.dismissReports(collection.id);
      }
      if (!mounted) return;
      setState(() {
        _reportedCollections = _reportedCollections.where((c) => c.id != collection.id).toList();
        _processingReportedIds.remove(collection.id);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _processingReportedIds.remove(collection.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Moderación (admin) — herramienta interna')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_checkingAccess) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_isAdmin) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Acceso denegado: esta pantalla requiere profiles.is_admin = true '
            'para el usuario logueado.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => Future.wait([_loadCollections(), _loadReportedCollections()]),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Text(
            'Más reportadas',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 4),
          const Text(
            'Colecciones ya publicadas con reportes abiertos. Revisá y '
            'rechazá si corresponde, o descartá los reportes si no.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          _buildReportedSection(),
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 8),
          const Text(
            'Pendientes',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 4),
          const Text(
            'Debería estar siempre vacío: las colecciones se publican '
            'automáticamente. Se deja por compatibilidad.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          _buildPendingSection(),
        ],
      ),
    );
  }

  Widget _buildReportedSection() {
    if (_loadingReported) {
      return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    }
    if (_reportedErrorMessage != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_reportedErrorMessage!),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _loadReportedCollections, child: const Text('Reintentar')),
        ],
      );
    }
    if (_reportedCollections.isEmpty) {
      return const Text('No hay colecciones con reportes abiertos.');
    }
    return Column(
      children: [
        for (final collection in _reportedCollections) ...[
          _buildReportedCard(collection),
          const Divider(height: 24),
        ],
      ],
    );
  }

  Widget _buildPendingSection() {
    if (_loadingCollections) {
      return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    }
    if (_errorMessage != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_errorMessage!),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _loadCollections, child: const Text('Reintentar')),
        ],
      );
    }
    if (_collections.isEmpty) {
      return const Text('No hay colecciones pendientes.');
    }
    return Column(
      children: [
        for (final collection in _collections) ...[
          _buildCollectionCard(collection),
          const Divider(height: 24),
        ],
      ],
    );
  }

  Widget _buildReportedCard(ReportedCollection collection) {
    final isProcessing = _processingReportedIds.contains(collection.id);
    final reasonCounts = <String, int>{};
    for (final reason in collection.reasons) {
      reasonCounts[reason] = (reasonCounts[reason] ?? 0) + 1;
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(collection.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(
                        'por ${collection.authorUsername}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '${collection.openReportCount} reporte${collection.openReportCount == 1 ? '' : 's'}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final entry in reasonCounts.entries)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text('• ${entry.key}${entry.value > 1 ? ' (x${entry.value})' : ''}', style: const TextStyle(fontSize: 13)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    key: Key('dismiss_${collection.id}'),
                    onPressed: isProcessing ? null : () => _resolveReported(collection, reject: false),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.grey, foregroundColor: Colors.white),
                    child: Text(isProcessing ? '...' : 'Descartar reportes'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    key: Key('rejectReported_${collection.id}'),
                    onPressed: isProcessing ? null : () => _resolveReported(collection, reject: true),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                    child: Text(isProcessing ? '...' : 'Rechazar colección'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCollectionCard(PendingCollection collection) {
    final isProcessing = _processingIds.contains(collection.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (collection.coverImageUrl != null) ...[
                  Image.network(
                    collection.coverImageUrl!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const SizedBox(width: 64, height: 64, child: Icon(Icons.broken_image)),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(collection.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(
                        'por ${collection.authorUsername}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Text(collection.description),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${collection.cards.length} cartas:', style: const TextStyle(fontWeight: FontWeight.w600)),
            for (final card in collection.cards.take(10))
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text(
                  '• ${card.text}${card.isRuleCancellation ? ' (anulación)' : ''}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            if (collection.cards.length > 10)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text(
                  '... y ${collection.cards.length - 10} más',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    key: Key('approve_${collection.id}'),
                    onPressed: isProcessing ? null : () => _resolve(collection, approve: true),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                    child: Text(isProcessing ? '...' : 'Aprobar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    key: Key('reject_${collection.id}'),
                    onPressed: isProcessing ? null : () => _resolve(collection, approve: false),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                    child: Text(isProcessing ? '...' : 'Rechazar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
