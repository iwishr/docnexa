import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:file_picker/file_picker.dart';

import '../../services/image_service.dart';
import '../../services/pdf_service.dart';

class ImageCompressorScreen extends StatefulWidget {
  const ImageCompressorScreen({super.key});

  @override
  State<ImageCompressorScreen> createState() => _ImageCompressorScreenState();
}

class _ImageCompressorScreenState extends State<ImageCompressorScreen> {
  Uint8List? _original;
  CompressionResult? _result;

  String _fileName = '';

  double _quality = 80;
  int _maxDimension = 1600;

  ImageOutputFormat _format = ImageOutputFormat.jpg;

  bool _isBusy = false;

  static const int maxFileSize = 15 * 1024 * 1024;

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

  Future<void> _selectImage() async {
    if (_isBusy) return;

    setState(() => _isBusy = true);

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png'],
      );

      if (file == null) return;

      final length = await file.length();

      if (length != null && length > maxFileSize) {
        throw const FormatException('Maximum image size is 15 MB.');
      }

      final buffer = BytesBuilder(copy: false);

      await for (final chunk in file.readAsByteStream()) {
        if (buffer.length + chunk.length > maxFileSize) {
          throw const FormatException('Maximum image size is 15 MB.');
        }

        buffer.add(chunk);
      }

      final bytes = buffer.takeBytes();

      await compute(validatePdfImage, bytes);

      if (!mounted) return;

      setState(() {
        _original = bytes;
        _fileName = file.name;
        _result = null;
      });
    } on FormatException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Unable to open the selected image.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _compress() async {
    final original = _original;

    if (original == null || _isBusy) return;

    setState(() {
      _isBusy = true;
      _result = null;
    });

    try {
      final CompressionJob job = (
        bytes: original,
        quality: _quality.round(),
        maxDimension: _maxDimension,
        format: _format,
      );

      final result = await compute(compressImage, job);

      if (!mounted) return;

      setState(() {
        _result = result;
      });

      if (result.bytes.length >= original.length) {
        _showMessage('Output is not smaller. Try lower resolution or quality.');
      } else {
        _showMessage('Image compressed successfully.');
      }
    } on FormatException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Unable to compress this image.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _saveImage() async {
    final result = _result;

    if (result == null || _isBusy) return;

    setState(() => _isBusy = true);

    try {
      final extension = _format == ImageOutputFormat.jpg ? 'jpg' : 'png';

      final mimeType = _format == ImageOutputFormat.jpg
          ? 'image/jpeg'
          : 'image/png';

      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save compressed image',
        fileName: 'DocNexa_${DateTime.now().millisecondsSinceEpoch}.$extension',
        bytes: result.bytes,
        mimeType: mimeType,
      );

      if (!mounted) return;

      if (saved != null) {
        _showMessage('Image saved successfully.');
      } else {
        _showMessage('Save cancelled.');
      }
    } catch (_) {
      _showMessage('Unable to save the image.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Widget _preview(String title, Uint8List? bytes) {
    return Expanded(
      child: Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              SizedBox(
                height: 130,
                width: double.infinity,
                child: bytes == null
                    ? const Icon(
                        Icons.image_outlined,
                        size: 42,
                        color: Colors.grey,
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          bytes,
                          cacheWidth: 500,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text(bytes == null ? 'Not available' : _formatSize(bytes.length)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final original = _original;
    final result = _result;
    final theme = Theme.of(context);

    final savedPercent = original != null && result != null
        ? (1 - result.bytes.length / original.length) * 100
        : 0.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Image Compressor')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            OutlinedButton(
              onPressed: _isBusy ? null : _selectImage,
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
                    'Select Image',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text('JPG, JPEG, PNG'),
                ],
              ),
            ),
            if (original != null) ...[
              const SizedBox(height: 12),
              Text(_fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                _preview('Original', original),
                _preview('Compressed', result?.bytes),
              ],
            ),
            if (result != null) ...[
              const SizedBox(height: 10),
              Card(
                elevation: 0,
                color: theme.colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        savedPercent >= 0
                            ? 'Storage saved'
                            : 'Output is larger',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${savedPercent.abs().toStringAsFixed(1)}%',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text('${result.width} × ${result.height} pixels'),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'Compression Settings',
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
                    Row(
                      children: [
                        const Expanded(child: Text('Image quality')),
                        Text(
                          _format == ImageOutputFormat.jpg
                              ? '${_quality.round()}%'
                              : 'Lossless',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Slider(
                      min: 10,
                      max: 100,
                      divisions: 90,
                      value: _quality,
                      label: '${_quality.round()}%',
                      onChanged: _isBusy || _format == ImageOutputFormat.png
                          ? null
                          : (value) {
                              setState(() {
                                _quality = value;
                                _result = null;
                              });
                            },
                    ),
                    const Divider(),
                    Row(
                      children: [
                        const Expanded(child: Text('Resolution')),
                        DropdownButton<int>(
                          value: _maxDimension,
                          items: const [
                            DropdownMenuItem(value: 0, child: Text('Original')),
                            DropdownMenuItem(
                              value: 2400,
                              child: Text('2400 px'),
                            ),
                            DropdownMenuItem(
                              value: 1600,
                              child: Text('1600 px'),
                            ),
                            DropdownMenuItem(
                              value: 1080,
                              child: Text('1080 px'),
                            ),
                            DropdownMenuItem(value: 720, child: Text('720 px')),
                          ],
                          onChanged: _isBusy
                              ? null
                              : (value) {
                                  if (value == null) return;

                                  setState(() {
                                    _maxDimension = value;
                                    _result = null;
                                  });
                                },
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      children: [
                        const Expanded(child: Text('Output format')),
                        DropdownButton<ImageOutputFormat>(
                          value: _format,
                          items: const [
                            DropdownMenuItem(
                              value: ImageOutputFormat.jpg,
                              child: Text('JPG'),
                            ),
                            DropdownMenuItem(
                              value: ImageOutputFormat.png,
                              child: Text('PNG'),
                            ),
                          ],
                          onChanged: _isBusy
                              ? null
                              : (value) {
                                  if (value == null) return;

                                  setState(() {
                                    _format = value;
                                    _result = null;
                                  });
                                },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'All image processing happens on your device.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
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
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: original == null || _isBusy ? null : _compress,
                  icon: const Icon(Icons.compress),
                  label: Text(_isBusy ? 'Processing...' : 'Compress Image'),
                ),
              ),
              if (result != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _isBusy ? null : _saveImage,
                    icon: const Icon(Icons.save_alt),
                    label: const Text('Save Image'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
