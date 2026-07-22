import 'package:flutter/material.dart';

/// Resultado de [showRatingDialog]: `null` si el usuario tocó "Ahora no" o
/// cerró el diálogo sin elegir.
class RatingResult {
  RatingResult({required this.score, this.review});

  /// 1 a 5 (impuesto también por el `check` de la tabla `ratings` en Supabase).
  final int score;
  final String? review;
}

/// Diálogo simple de "califica esta colección": selector de 1 a 5 estrellas
/// + reseña opcional. Sin pulido especial de theme (mismo criterio que las
/// demás confirmaciones de la app, ej. "Borrar colección"): es un `AlertDialog`
/// estándar de Material.
Future<RatingResult?> showRatingDialog(
  BuildContext context, {
  required String collectionName,
}) {
  return showDialog<RatingResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _RatingDialog(collectionName: collectionName),
  );
}

class _RatingDialog extends StatefulWidget {
  const _RatingDialog({required this.collectionName});

  final String collectionName;

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  int _score = 0;
  final _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('¿Qué te pareció "${widget.collectionName}"?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final starValue = i + 1;
              return IconButton(
                onPressed: () => setState(() => _score = starValue),
                icon: Icon(
                  starValue <= _score ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _reviewController,
            maxLines: 3,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Escribe una reseña (opcional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Ahora no'),
        ),
        FilledButton(
          onPressed: _score == 0
              ? null
              : () {
                  final review = _reviewController.text.trim();
                  Navigator.of(context).pop(
                    RatingResult(score: _score, review: review.isEmpty ? null : review),
                  );
                },
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}
