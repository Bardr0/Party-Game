import 'package:flutter/material.dart';

import '../widgets/report_dialog.dart';
import 'block_service.dart';
import 'marketplace_error_messages.dart';
import 'report_service.dart';
import 'require_auth.dart';

/// Flujo completo de "Reportar" (requisito de la política de UGC de Google
/// Play): abre el diálogo de motivo, exige sesión, inserta en `reports` y
/// confirma. Compartido entre MarketplaceDetailScreen y el menú de tres
/// puntos de cada tarjeta en MarketplaceScreen.
Future<void> reportListingFlow(
  BuildContext context, {
  required String collectionId,
  ReportService? reportService,
}) async {
  final reason = await showReportDialog(context);
  if (reason == null) return; // cancelado
  if (!context.mounted) return;

  await requireAuth(context, () async {
    try {
      await (reportService ?? ReportService()).reportCollection(
        collectionId: collectionId,
        reason: reason,
      );
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Gracias'),
          content: const Text('Gracias, tu reporte fue enviado y será revisado.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('No se pudo enviar el reporte'),
          content: Text(friendlyMarketplaceError(error)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }
  });
}

/// Flujo completo de "Bloquear autor": confirma, exige sesión, hace upsert
/// en `blocked_users` y confirma. Devuelve `true` solo si el bloqueo se
/// aplicó (para que el llamador sepa si debe refrescar el listado).
Future<bool> blockAuthorFlow(
  BuildContext context, {
  required String ownerId,
  required String authorUsername,
  BlockService? blockService,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Bloquear autor'),
      content: Text('¿Bloquear a "$authorUsername"? Ya no verás sus colecciones en el marketplace.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Bloquear'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  if (!context.mounted) return false;

  var blocked = false;
  await requireAuth(context, () async {
    try {
      await (blockService ?? BlockService()).blockUser(ownerId);
      blocked = true;
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Autor bloqueado'),
          content: const Text('Ya no verás sus colecciones en el marketplace.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('No se pudo bloquear'),
          content: Text(friendlyMarketplaceError(error)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }
  });
  return blocked;
}
