import 'package:flutter/material.dart';

/// Diálogo de "reportar contenido" (requisito de la política de UGC de
/// Google Play): selector de motivo + texto libre si es "Otro". Devuelve el
/// motivo final como String, o `null` si se canceló.
Future<String?> showReportDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _ReportDialog(),
  );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  static const _reasons = [
    'Contenido ofensivo',
    'Spam',
    'Contenido inapropiado para la clasificación de edad',
    'Otro',
  ];

  String _selectedReason = _reasons.first;
  final _otherController = TextEditingController();

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  bool get _isOther => _selectedReason == 'Otro';
  bool get _canSubmit => !_isOther || _otherController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reportar colección'),
      content: SingleChildScrollView(
        child: RadioGroup<String>(
          groupValue: _selectedReason,
          onChanged: (value) => setState(() => _selectedReason = value!),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final reason in _reasons)
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(reason),
                  value: reason,
                ),
              if (_isOther)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextField(
                    controller: _otherController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Describe el motivo...',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _canSubmit
              ? () {
                  final reason = _isOther ? _otherController.text.trim() : _selectedReason;
                  Navigator.of(context).pop(reason);
                }
              : null,
          child: const Text('Enviar reporte'),
        ),
      ],
    );
  }
}
