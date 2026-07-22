import 'package:flutter/material.dart';

import '../../services/moderation_service.dart';

/// Herramienta interna de moderación: lista las colecciones `pending` del
/// marketplace y permite aprobar/rechazar.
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
    if (isAdmin) await _loadCollections();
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
    if (_loadingCollections) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _loadCollections, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    if (_collections.isEmpty) {
      return const Center(child: Text('No hay colecciones pendientes.'));
    }
    return RefreshIndicator(
      onRefresh: _loadCollections,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _collections.length,
        separatorBuilder: (_, __) => const Divider(height: 24),
        itemBuilder: (context, index) => _buildCollectionCard(_collections[index]),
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
