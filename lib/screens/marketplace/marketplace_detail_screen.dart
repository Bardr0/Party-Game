import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../services/marketplace_error_messages.dart';
import '../../services/marketplace_service.dart';
import '../../services/require_auth.dart';
import '../../services/trust_safety_actions.dart';
import '../../theme.dart';
import '../../widgets/diagonal_stripes.dart';
import '../../widgets/entrance_animations.dart';

/// Detalle de una colección del marketplace: portada grande, autor,
/// descripción completa, downloads/rating, y los botones "Descargar",
/// "Reportar" y "Bloquear autor" (requisito de la política de UGC de
/// Google Play, ver `trust_safety_actions.dart`).
///
/// "Descargar" (`requireAuth` de por medio):
///  1. Trae la colección + todas sus cartas en una sola query
///     ([MarketplaceService.fetchCollectionDetail], evita N+1).
///  2. Baja los bytes de la portada (si tiene) para poder guardarla como
///     `coverImageBytes` local, igual que cualquier otra colección.
///  3. Convierte todo a `CollectionPack`/`PackCard` e inserta en el estado de
///     GameShell vía [onPackDownloaded] (la conversión con `_uid()` vive en
///     GameShell, ver `GameShell._addDownloadedPack`).
///  4. Registra la descarga en el backend (`record_download`) en segundo
///     plano — un fallo ahí NUNCA revierte la descarga local ya hecha.
///  5. Muestra el mensaje de éxito y vuelve hasta la raíz del Navigator
///     (GameShell ya quedó mostrando CollectionsScreen).
///
/// Si se bloquea al autor desde acá, se hace `pop(true)` (en vez del `pop()`
/// normal del botón atrás) para que `MarketplaceScreen` sepa que debe
/// refrescar el listado.
class MarketplaceDetailScreen extends StatefulWidget {
  const MarketplaceDetailScreen({
    super.key,
    required this.listing,
    required this.onPackDownloaded,
    this.marketplaceService,
  });

  final MarketplaceListing listing;

  /// Ver `CollectionsScreen.onDownloadPack` / `GameShell._addDownloadedPack`.
  final void Function(MarketplaceCollectionDetail detail, Uint8List? coverImageBytes) onPackDownloaded;

  /// Inyectable para tests; en la app real usa el `MarketplaceService()` por
  /// defecto.
  final MarketplaceService? marketplaceService;

  @override
  State<MarketplaceDetailScreen> createState() => _MarketplaceDetailScreenState();
}

class _MarketplaceDetailScreenState extends State<MarketplaceDetailScreen> {
  late final MarketplaceService _service = widget.marketplaceService ?? MarketplaceService();

  bool _downloading = false;

  MarketplaceListing get listing => widget.listing;

  void _onDownloadPressed() {
    requireAuth(context, _download);
  }

  Future<void> _download() async {
    setState(() => _downloading = true);

    try {
      final detail = await _service.fetchCollectionDetail(listing.id);
      final coverBytes = detail.coverImageUrl != null
          ? await _downloadCoverBytes(detail.coverImageUrl!)
          : null;

      widget.onPackDownloaded(detail, coverBytes);

      // Fire-and-forget a propósito (punto 5 del pedido): no se espera a que
      // termine ni se deja que un fallo acá afecte la descarga local, que ya
      // se completó con éxito arriba.
      unawaited(_recordDownloadBestEffort());

      if (!mounted) return;
      await _showDialog(title: '¡Listo!', message: 'Colección descargada, ya la puedes usar en tus partidas.');
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      setState(() => _downloading = false);
      await _showDialog(title: 'No se pudo descargar', message: friendlyMarketplaceError(error));
    }
  }

  Future<Uint8List?> _downloadCoverBytes(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) return response.bodyBytes;
    } catch (_) {
      // Si falla bajar la portada, se descarga igual la colección sin
      // portada (usa el patrón de rayas diagonales localmente) — mejor que
      // fallar toda la descarga por esto.
    }
    return null;
  }

  Future<void> _recordDownloadBestEffort() async {
    try {
      await _service.recordDownload(listing.id);
    } catch (error) {
      // Silencioso a propósito (punto 5 del pedido): la descarga local ya
      // está hecha; esto solo alimenta downloads_count en el servidor, no
      // afecta la experiencia del usuario si falla.
      debugPrint('record_download falló (no bloqueante): $error');
    }
  }

  Future<void> _onReportPressed() {
    return reportListingFlow(context, collectionId: listing.id);
  }

  Future<void> _onBlockAuthorPressed() async {
    final blocked = await blockAuthorFlow(
      context,
      ownerId: listing.ownerId,
      authorUsername: listing.authorUsername,
    );
    if (!mounted || !blocked) return;
    // Señala a MarketplaceScreen que debe refrescar (el autor bloqueado ya
    // no debe seguir apareciendo).
    Navigator.of(context).pop(true);
  }

  Future<void> _showDialog({required String title, required String message}) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              RoundIconButton(icon: '←', onPressed: () => Navigator.of(context).pop()),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  listing.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PcgText.heading(size: 22),
                ),
              ),
              const SizedBox(width: 8),
              RoundIconButton(icon: '🚩', onPressed: _onReportPressed),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              PopIn(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(pcgCardRadius),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Container(
                      decoration: BoxDecoration(border: Border.all(color: PcgColors.ink, width: pcgCardBorderW)),
                      child: listing.coverImageUrl != null
                          ? Image.network(
                              listing.coverImageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _buildFallbackCover(),
                            )
                          : _buildFallbackCover(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'por ${listing.authorUsername}',
                      style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
                    ),
                  ),
                  GestureDetector(
                    onTap: _onBlockAuthorPressed,
                    child: Text(
                      'Bloquear autor',
                      style: PcgText.body(size: 13, color: PcgColors.primary, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '⬇ ${listing.downloadsCount} descargas  ·  ⭐ ${listing.ratingAvg.toStringAsFixed(1)}',
                style: PcgText.body(size: 14, weight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Text(
                listing.description.isNotEmpty ? listing.description : 'Sin descripción.',
                style: PcgText.body(size: 15).copyWith(height: 1.4),
              ),
              const SizedBox(height: 28),
              if (_downloading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: PcgColors.ink),
                    ),
                  ),
                ),
              PillButton(
                key: const Key('downloadCollectionButton'),
                label: _downloading ? 'Descargando...' : 'Descargar',
                onPressed: _downloading ? null : _onDownloadPressed,
                background: PcgColors.success,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackCover() {
    return Stack(
      fit: StackFit.expand,
      children: [
        DiagonalStripes(color: PcgColors.tertiary),
        const Center(child: Text('🛍️', style: TextStyle(fontSize: 56))),
      ],
    );
  }
}
