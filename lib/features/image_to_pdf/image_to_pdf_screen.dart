import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:file_picker/file_picker.dart';

import '../../services/pdf_service.dart';

class ImageToPdfScreen extends StatefulWidget {
  const ImageToPdfScreen({super.key});

  @override
  State<ImageToPdfScreen> createState() => _ImageToPdfScreenState();
}

class _SelectedImage {
  final String name;
  final Uint8List bytes;
  int turns = 0;

  _SelectedImage({required this.name, required this.bytes});
}

class _ImageToPdfScreenState extends State<ImageToPdfScreen> {
  final List<_SelectedImage> _images = [];

  final TextEditingController _fileName = TextEditingController(
    text: 'DocNexa',
  );

  PdfQuality _quality = PdfQuality.balanced;
  PdfPaperSize _paperSize = PdfPaperSize.a4;
  PdfOrientation _orientation = PdfOrientation.automatic;

  double _margin = 12;
  bool _isBusy = false;

  static const int maxImages = 10;
  static const int maxTotalSize = 25 * 1024 * 1024;

  int get _totalSize =>
      _images.fold(0, (total, image) => total + image.bytes.length);

  @override
  void dispose() {
    _fileName.dispose();
    super.dispose();
  }

  String _formatSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }

    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _moveImage(int from, int to) {
    if (to < 0 || to >= _images.length) return;

    setState(() {
      final image = _images.removeAt(from);
      _images.insert(to, image);
    });
  }

  Future<void> _pickImages() async {
    if (_isBusy) return;

    setState(() => _isBusy = true);

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png'],
      );

      for (final file in files) {
        if (!mounted) return;

        if (_images.length >= maxImages) {
          _showMessage('Maximum 10 images allowed.');
          break;
        }

        try {
          final length = await file.length();
          final remaining = maxTotalSize - _totalSize;

          if (length != null && length > remaining) {
            _showMessage('Combined 25 MB limit reached.');
            continue;
          }

          final buffer = BytesBuilder(copy: false);

          await for (final chunk in file.readAsByteStream()) {
            if (buffer.length + chunk.length > remaining) {
              throw const FormatException(
                'Image exceeds the available size limit.',
              );
            }

            buffer.add(chunk);
          }

          final bytes = buffer.takeBytes();

          await compute(validatePdfImage, bytes);

          if (!mounted) return;

          setState(() {
            _images.add(_SelectedImage(name: file.name, bytes: bytes));
          });
        } on FormatException catch (error) {
          _showMessage(error.message);
        } catch (_) {
          _showMessage('An image could not be opened.');
        }
      }
    } catch (_) {
      _showMessage('Unable to select images.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _convertToPdf() async {
    if (_images.isEmpty || _isBusy) return;

    var name = _fileName.text.trim();

    if (name.isEmpty || RegExp(r'[<>:"/\\|?*\x00-\x1F]').hasMatch(name)) {
      _showMessage('Please enter a valid filename.');
      return;
    }

    if (!name.toLowerCase().endsWith('.pdf')) {
      name = '$name.pdf';
    }

    FocusScope.of(context).unfocus();

    setState(() => _isBusy = true);

    try {
      final PdfJob job = (
        images: _images
            .map((image) => (bytes: image.bytes, turns: image.turns))
            .toList(),
        quality: _quality,
        paperSize: _paperSize,
        orientation: _orientation,
        margin: _margin,
      );

      final bytes = await compute(generateImagePdf, job);

      if (!mounted) return;

      final savedFile = await FilePicker.saveFile(
        dialogTitle: 'Save PDF',
        fileName: name,
        bytes: bytes,
        mimeType: 'application/pdf',
      );

      if (!mounted) return;

      if (savedFile == null) {
        _showMessage('Save cancelled.');
      } else {
        _showMessage('Saved successfully: ${_formatSize(bytes.length)}');
      }
    } on FormatException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Unable to create PDF. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Widget _setting<T>({
    required String title,
    required T value,
    required Map<T, String> choices,
    required ValueChanged<T?> onChanged,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(title)),
          DropdownButton<T>(
            value: value,
            onChanged: _isBusy || !enabled ? null : onChanged,
            items: choices.entries.map((entry) {
              return DropdownMenuItem<T>(
                value: entry.key,
                child: Text(entry.value),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _imageCard(int index) {
    final item = _images[index];

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: RotatedBox(
                    quarterTurns: item.turns % 4,
                    child: Image.memory(
                      item.bytes,
                      width: 70,
                      height: 70,
                      cacheWidth: 160,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) {
                        return const Icon(Icons.broken_image);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Page ${index + 1} • '
                        '${_formatSize(item.bytes.length)}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Move up',
                  icon: const Icon(Icons.arrow_upward),
                  onPressed: _isBusy || index == 0
                      ? null
                      : () => _moveImage(index, index - 1),
                ),
                IconButton(
                  tooltip: 'Move down',
                  icon: const Icon(Icons.arrow_downward),
                  onPressed: _isBusy || index == _images.length - 1
                      ? null
                      : () => _moveImage(index, index + 1),
                ),
                IconButton(
                  tooltip: 'Rotate image',
                  icon: const Icon(Icons.rotate_right),
                  onPressed: _isBusy
                      ? null
                      : () {
                          setState(() => item.turns++);
                        },
                ),
                IconButton(
                  tooltip: 'Remove image',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: _isBusy
                      ? null
                      : () {
                          setState(() {
                            _images.removeAt(index);
                          });
                        },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Image to PDF')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            OutlinedButton(
              onPressed: _isBusy ? null : _pickImages,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: const Column(
                children: [
                  Icon(Icons.add_photo_alternate_outlined, size: 38),
                  SizedBox(height: 8),
                  Text(
                    'Add Images',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text('JPG, JPEG, PNG'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${_images.length}/10 images • '
              '${_formatSize(_totalSize)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            if (_images.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Add images to create your PDF.')),
              ),
            for (int i = 0; i < _images.length; i++) _imageCard(i),
            const SizedBox(height: 14),
            Text(
              'PDF Settings',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _fileName,
                      enabled: !_isBusy,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: 'PDF filename',
                        suffixText: '.pdf',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _setting(
                      title: 'Page size',
                      value: _paperSize,
                      choices: const {
                        PdfPaperSize.a4: 'A4',
                        PdfPaperSize.a3: 'A3',
                        PdfPaperSize.letter: 'Letter',
                        PdfPaperSize.imageFit: 'Image fit',
                      },
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _paperSize = value);
                        }
                      },
                    ),
                    const Divider(),
                    _setting(
                      title: 'Orientation',
                      value: _orientation,
                      enabled: _paperSize != PdfPaperSize.imageFit,
                      choices: const {
                        PdfOrientation.automatic: 'Auto',
                        PdfOrientation.portrait: 'Portrait',
                        PdfOrientation.landscape: 'Landscape',
                      },
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _orientation = value);
                        }
                      },
                    ),
                    const Divider(),
                    _setting(
                      title: 'Margin',
                      value: _margin,
                      choices: {
                        0.0: 'None',
                        12.0: 'Small',
                        24.0: 'Medium',
                        36.0: 'Large',
                      },
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _margin = value);
                        }
                      },
                    ),
                    const Divider(),
                    _setting(
                      title: 'Quality',
                      value: _quality,
                      choices: const {
                        PdfQuality.high: 'High',
                        PdfQuality.balanced: 'Balanced',
                        PdfQuality.small: 'Small file',
                      },
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _quality = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Your images are processed on this device.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isBusy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
              ],
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: _images.isEmpty || _isBusy ? null : _convertToPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(_isBusy ? 'Processing...' : 'Convert & Save PDF'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
