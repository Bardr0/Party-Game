import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme.dart';

/// "Nueva colección": nombre, descripción y portada, calcada del formulario
/// que antes vivía embebido en `CollectionsScreen`.
class NewPackScreen extends StatefulWidget {
  const NewPackScreen({
    super.key,
    required this.onBack,
    required this.onSave,
  });

  final VoidCallback onBack;
  final void Function(
    String name,
    String description,
    Uint8List? coverBytes,
    bool breakSelected,
  )
  onSave;

  @override
  State<NewPackScreen> createState() => _NewPackScreenState();
}

class _NewPackScreenState extends State<NewPackScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  Uint8List? _coverBytes;
  String? _coverName;
  bool _breakSelected = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _coverBytes = bytes;
      _coverName = file.name;
    });
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    widget.onSave(name, _descController.text.trim(), _coverBytes, _breakSelected);
  }

  @override
  Widget build(BuildContext context) {
    Widget typeButton(String label, bool isBreakOption) {
      final isActive = _breakSelected == isBreakOption;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _breakSelected = isBreakOption),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isActive ? PcgColors.tertiary : PcgColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PcgColors.ink, width: pcgBorderW),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: PcgText.heading(
                size: 14,
                color: isActive ? PcgColors.cream : PcgColors.ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              RoundIconButton(icon: '←', onPressed: widget.onBack),
              const SizedBox(width: 12),
              Text('Nueva colección', style: PcgText.heading(size: 22)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la colección',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Descripción de la colección',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Tipo de colección',
                style: PcgText.body(size: 13, weight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  typeButton('Normal', false),
                  const SizedBox(width: 10),
                  typeButton('Break', true),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Portada de la colección',
                style: PcgText.body(size: 13, weight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _pickCoverImage,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PcgColors.cream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PcgColors.ink, width: 2),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text('Elegir imagen…', style: PcgText.body(size: 13)),
                ),
              ),
              if (_coverBytes != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PcgColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PcgColors.ink, width: 2),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _coverBytes!,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _coverName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PcgText.body(
                            size: 12,
                            color: PcgColors.ink.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              PillButton(
                label: 'Crear colección',
                onPressed: _save,
                background: PcgColors.success,
                shadowOffset: const Offset(4, 4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
