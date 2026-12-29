import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

typedef Photo = ({Uint8List bytes, String type});

Future<Photo> readPropertyPhoto(XFile file) async {
  if (await file.length() > 5 * 1024 * 1024) {
    throw const FormatException('Each photo must be 5 MB or smaller.');
  }
  final bytes = await file.readAsBytes();
  bool starts(List<int> prefix) =>
      bytes.length >= prefix.length &&
      Iterable.generate(prefix.length).every((i) => bytes[i] == prefix[i]);
  final type = starts([255, 216, 255])
      ? 'jpeg'
      : starts([137, 80, 78, 71, 13, 10, 26, 10])
      ? 'png'
      : starts('RIFF'.codeUnits) &&
            bytes.length >= 12 &&
            String.fromCharCodes(bytes, 8, 12) == 'WEBP'
      ? 'webp'
      : null;
  if (type == null) {
    throw const FormatException('Choose only JPG, PNG or WebP photos.');
  }
  return (bytes: bytes, type: type);
}

class PropertyForm extends StatefulWidget {
  const PropertyForm({
    super.key,
    required this.row,
    required this.save,
    required this.saving,
    required this.cancel,
    this.picker,
  });
  final Map? row;
  final ImagePicker? picker;
  final bool saving;
  final VoidCallback cancel;
  final Future<String?> Function(Map<String, String>, List<MultipartFile>) save;
  @override
  State<PropertyForm> createState() => _PropertyFormState();
}

class _PropertyFormState extends State<PropertyForm> {
  final key = GlobalKey<FormState>();
  final fields = <String, String>{};
  final photos = <Photo>[];
  bool picking = false;
  String error = '';
  Future<void> pick() async {
    setState(() {
      picking = true;
      error = '';
    });
    try {
      final files = await (widget.picker ?? ImagePicker()).pickMultiImage(
        requestFullMetadata: false,
      );
      if (files.length + photos.length > 8) {
        throw const FormatException('Choose up to eight photos in total.');
      }
      final added = <Photo>[];
      for (final file in files) {
        added.add(await readPropertyPhoto(file));
      }
      if (mounted) photos.addAll(added);
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not open the photos. Check access and try again.';
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> submit() async {
    if (!key.currentState!.validate()) return;
    if (widget.row == null && photos.length < 3) {
      setState(() => error = 'Choose at least three photos.');
      return;
    }
    setState(() => error = '');
    final result = await widget.save(Map.of(fields), [
      for (final (i, p) in photos.indexed)
        MultipartFile.fromBytes(
          p.bytes,
          filename: 'property-$i.${p.type == 'jpeg' ? 'jpg' : p.type}',
          contentType: DioMediaType('image', p.type),
        ),
    ]);
    if (mounted && result != null) setState(() => error = result);
  }

  Widget field(String name, String label, {int? limit, int lines = 1}) {
    final rent = name == 'monthly_rent';
    return TextFormField(
      initialValue: widget.row?[name]?.toString() ?? '',
      maxLines: lines,
      maxLength: limit,
      keyboardType: limit == null
          ? TextInputType.numberWithOptions(decimal: rent)
          : lines > 1
          ? TextInputType.multiline
          : TextInputType.text,
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        prefixIcon: rent ? const Icon(Icons.payments_outlined) : null,
        labelText: label,
        alignLabelWithHint: true,
        errorMaxLines: 3,
      ),
      validator: (value) {
        final v = value?.trim() ?? '';
        fields[name] = v;
        if (v.isEmpty) return 'Enter $label';
        if (limit != null) return null;
        if (rent) {
          if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(v) ||
              double.parse(v) <= 0) {
            return 'Enter positive rent with up to two decimal places.';
          }
        } else {
          final n = int.tryParse(v);
          if (name == 'total_rooms' && (n == null || n < 1 || n > 100000)) {
            return 'Enter 1 to 100,000 rooms.';
          }
          if (name == 'available_rooms' &&
              (n == null ||
                  n < 0 ||
                  n > (int.tryParse(fields['total_rooms'] ?? '') ?? 0))) {
            return 'Enter zero to the total room count.';
          }
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget section(IconData icon, String title) => Row(
      children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: colors.primary.withValues(alpha: .1),
          child: Icon(icon, size: 19, color: colors.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: AbsorbPointer(
        absorbing: picking || widget.saving,
        child: Form(
          key: key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      colors.primary.withValues(alpha: .15),
                      colors.primary.withValues(alpha: .04),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    section(Icons.apartment, 'Property details'),
                    Text(
                      widget.row == null
                          ? 'Save your listing as a draft, then publish it when ready.'
                          : 'Existing photos will stay unchanged.',
                    ),
                  ],
                ),
              ),
              field('name', 'Property name', limit: 120),
              field('address', 'Complete address', limit: 250, lines: 2),
              section(Icons.door_front_door_outlined, 'Rent and rooms'),
              field('monthly_rent', 'Monthly rent (PHP)'),
              field('total_rooms', 'Total rooms'),
              field('available_rooms', 'Available rooms'),
              section(Icons.notes_outlined, 'About the property'),
              field('description', 'Description', limit: 1500, lines: 5),
              if (widget.row == null) ...[
                section(
                  Icons.photo_library_outlined,
                  'Listing photos \u00b7 ${photos.length}/8',
                ),
                const Text(
                  'Choose 3–8 JPG, PNG or WebP photos, up to 5 MB each. The first photo is the cover.',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (i, p) in photos.indexed)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          children: [
                            Image.memory(
                              p.bytes,
                              width: 96,
                              height: 96,
                              cacheWidth: 220,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox.square(
                                dimension: 96,
                                child: Icon(Icons.broken_image),
                              ),
                            ),
                            if (i == 0)
                              const Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: ColoredBox(
                                  color: Colors.black87,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(vertical: 3),
                                    child: Text(
                                      'Cover',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              right: 0,
                              top: 0,
                              child: IconButton.filled(
                                tooltip: 'Remove photo ${i + 1}',
                                onPressed: () =>
                                    setState(() => photos.removeAt(i)),
                                icon: const Icon(Icons.close),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (photos.length < 8)
                  OutlinedButton.icon(
                    onPressed: pick,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Choose photos'),
                  ),
              ],
              if (error.isNotEmpty)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (picking || widget.saving) const LinearProgressIndicator(),
              FilledButton(
                onPressed: picking || widget.saving ? null : submit,
                child: Text(widget.row == null ? 'Save draft' : 'Save changes'),
              ),
              TextButton(onPressed: widget.cancel, child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
  }
}
