import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';

import '../../services/pdf_render_service.dart';

class PdfToImageScreen extends StatefulWidget {
  const PdfToImageScreen({super.key});

  @override
  State<PdfToImageScreen> createState() => _PdfToImageScreenState();
}

class _PdfToImageScreenState extends State<PdfToImageScreen> {
  static const green = Color(0xFF059669);

  Uint8List? _pdfBytes;
  Uint8List? _preview;

  String _fileName = '';
  String _status = '';

  int _pageCount = 0;

  bool _busy = false;
  bool _allPages = true;

  double? _progress;

  PdfConversionMode _mode = PdfConversionMode.pages;
  PdfImageQuality _quality = PdfImageQuality.normal;
  PdfOutputFormat _format = PdfOutputFormat.jpg;

  List<PdfExportImage> _results = [];

  final _firstPage = TextEditingController(text: '1');
  final _lastPage = TextEditingController(text: '1');

  @override
  void dispose() {
    _firstPage.dispose();
    _lastPage.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _fileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  void _setBusy(String status) {
    setState(() {
      _busy = true;
      _status = status;
      _progress = null;
    });
  }

  void _finishBusy() {
    if (!mounted) return;

    setState(() {
      _busy = false;
      _status = '';
      _progress = null;
    });
  }

  Future<void> _pickPdf() async {
    if (_busy) return;

    _setBusy('Opening file picker...');

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (file == null || !mounted) return;

      setState(() => _status = 'Reading PDF...');

      final length = await file.length();

      if (length != null && length > PdfRenderService.maxFileSize) {
        throw const FormatException('Please select a PDF smaller than 25 MB.');
      }

      final builder = BytesBuilder(copy: true);

      await for (final chunk in file.readAsByteStream()) {
        if (builder.length + chunk.length > PdfRenderService.maxFileSize) {
          throw const FormatException('The PDF exceeds the 25 MB limit.');
        }

        builder.add(chunk);
      }

      final bytes = builder.takeBytes();

      final info = await PdfRenderService.inspectPdf(bytes);

      if (!mounted) return;

      setState(() {
        _pdfBytes = bytes;
        _fileName = file.name;
        _preview = info.thumbnail;
        _pageCount = info.pageCount;
        _firstPage.text = '1';
        _lastPage.text = _pageCount.toString();
        _allPages = _pageCount <= PdfRenderService.maxPages;

        if (!_allPages) {
          _lastPage.text = PdfRenderService.maxPages.toString();
        }

        _results = [];
      });

      if (_pageCount > PdfRenderService.maxPages) {
        _message('Choose up to 30 pages per conversion.');
      }
    } on FormatException catch (error) {
      _message(error.message.toString());
    } catch (_) {
      _message(
        'Unable to open this PDF. It may be damaged '
        'or password-protected.',
      );
    } finally {
      _finishBusy();
    }
  }

  Future<void> _convert() async {
    if (_busy || _pdfBytes == null) return;

    FocusScope.of(context).unfocus();

    final start = _allPages ? 1 : int.tryParse(_firstPage.text);

    final end = _allPages ? _pageCount : int.tryParse(_lastPage.text);

    if (start == null ||
        end == null ||
        start < 1 ||
        end < start ||
        end > _pageCount) {
      _message('Please enter a valid page range.');
      return;
    }

    if (end - start + 1 > PdfRenderService.maxPages) {
      _message('Please select no more than 30 pages.');
      return;
    }

    _setBusy(
      _mode == PdfConversionMode.pages
          ? 'Converting PDF pages...'
          : 'Extracting embedded images...',
    );

    setState(() => _results = []);

    try {
      final results = await PdfRenderService.convert(
        pdfBytes: _pdfBytes!,
        mode: _mode,
        quality: _quality,
        format: _format,
        firstPage: start,
        lastPage: end,
        onProgress: (completed, total) {
          if (!mounted) return;

          setState(() {
            _progress = completed / total;
            _status = 'Processing $completed of $total';
          });
        },
      );

      if (!mounted) return;

      setState(() => _results = results);

      _message('${results.length} image(s) created successfully.');
    } on FormatException catch (error) {
      _message(error.message.toString());
    } catch (_) {
      _message(
        'Conversion failed. Try a smaller page range '
        'or normal quality.',
      );
    } finally {
      _finishBusy();
    }
  }

  Future<void> _saveImage(PdfExportImage image) async {
    if (_busy) return;

    _setBusy('Saving image...');

    try {
      final saved = await FilePicker.saveFile(
        fileName: image.name,
        bytes: image.bytes,
        mimeType: image.name.endsWith('.png') ? 'image/png' : 'image/jpeg',
      );

      if (saved != null) {
        _message('Image saved successfully.');
      }
    } catch (_) {
      _message('Unable to save the image.');
    } finally {
      _finishBusy();
    }
  }

  Future<void> _saveAll() async {
    if (_busy || _results.isEmpty) return;

    if (_results.length == 1) {
      await _saveImage(_results.first);
      return;
    }

    _setBusy('Creating ZIP file...');

    try {
      final zip = await compute(buildPdfImagesZip, _results);

      final base = _fileName
          .replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '')
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

      final name = base.isEmpty ? 'DocNexa' : base;

      final saved = await FilePicker.saveFile(
        fileName: '${name}_images.zip',
        bytes: zip,
        mimeType: 'application/zip',
      );

      if (saved != null) {
        _message('All images saved successfully.');
      }
    } catch (_) {
      _message('Unable to save the ZIP file.');
    } finally {
      _finishBusy();
    }
  }

  void _removeFile() {
    if (_busy) return;

    setState(() {
      _pdfBytes = null;
      _preview = null;
      _fileName = '';
      _pageCount = 0;
      _results = [];
    });
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _modeCard({
    required PdfConversionMode mode,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final selected = _mode == mode;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: selected ? green.withValues(alpha: 0.08) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? green : Colors.grey.shade300),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: Icon(icon, color: green, size: 28),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(description),
        ),
        trailing: Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
          color: selected ? green : Colors.grey,
        ),
        onTap: _busy
            ? null
            : () {
                setState(() {
                  _mode = mode;
                  _results = [];
                });
              },
      ),
    );
  }

  Widget _selectOption({
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? green.withValues(alpha: 0.09) : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? green : Colors.grey.shade300),
          ),
          child: Column(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selected ? green : null,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageField(TextEditingController controller, String label) {
    return Expanded(
      child: TextField(
        controller: controller,
        enabled: !_busy,
        keyboardType: TextInputType.number,
        onChanged: (_) {
          if (_results.isNotEmpty) {
            setState(() => _results = []);
          }
        },
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _uploadCard() {
    if (_pdfBytes == null) {
      return OutlinedButton(
        onPressed: _busy ? null : _pickPdf,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.all(28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          side: const BorderSide(color: green),
        ),
        child: const Column(
          children: [
            Icon(Icons.upload_file_outlined, color: green, size: 48),
            SizedBox(height: 12),
            Text(
              'Select PDF file',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 6),
            Text('Maximum file size: 25 MB', style: TextStyle(fontSize: 12)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          if (_preview != null)
            Container(
              height: 180,
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Image.memory(
                _preview!,
                fit: BoxFit.contain,
                cacheWidth: 600,
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.picture_as_pdf, color: green, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_pageCount pages • '
                      '${_fileSize(_pdfBytes!.length)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove PDF',
                onPressed: _busy ? null : _removeFile,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _busy ? null : _pickPdf,
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Change PDF'),
          ),
        ],
      ),
    );
  }

  Widget _resultsSection() {
    final totalBytes = _results.fold<int>(
      0,
      (total, image) => total + image.bytes.length,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('Conversion results'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: green.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: green, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_results.length} image(s) ready',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('Total size: ${_fileSize(totalBytes)}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final image in _results)
          Card(
            elevation: 0,
            child: ListTile(
              contentPadding: const EdgeInsets.all(8),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.memory(
                  image.bytes,
                  width: 56,
                  height: 64,
                  fit: BoxFit.contain,
                  cacheWidth: 160,
                ),
              ),
              title: Text(
                image.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(_fileSize(image.bytes.length)),
              trailing: IconButton(
                tooltip: 'Save image',
                onPressed: _busy ? null : () => _saveImage(image),
                icon: const Icon(Icons.download_outlined, color: green),
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy ? null : _saveAll,
          icon: const Icon(Icons.download),
          label: Text(
            _results.length == 1 ? 'Save image' : 'Save all images as ZIP',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: green,
            padding: const EdgeInsets.all(16),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'PDF to Image',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: false,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Convert or extract images',
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Turn PDF pages into images or extract '
                'pictures from your document.',
              ),
              const SizedBox(height: 20),

              _uploadCard(),

              _sectionTitle('Conversion mode'),

              _modeCard(
                mode: PdfConversionMode.pages,
                icon: Icons.description_outlined,
                title: 'Convert PDF pages',
                description: 'Create one image for each complete PDF page.',
              ),

              _modeCard(
                mode: PdfConversionMode.extractImages,
                icon: Icons.collections_outlined,
                title: 'Extract embedded images',
                description: 'Extract individual images stored inside the PDF.',
              ),

              if (_pdfBytes != null) ...[
                _sectionTitle('Page selection'),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('All pages'),
                  subtitle: Text('$_pageCount pages in this PDF'),
                  value: _allPages,
                  onChanged: _busy || _pageCount > PdfRenderService.maxPages
                      ? null
                      : (value) {
                          setState(() {
                            _allPages = value;
                            _results = [];
                          });
                        },
                ),

                if (!_allPages)
                  Row(
                    children: [
                      _pageField(_firstPage, 'From page'),
                      const SizedBox(width: 12),
                      _pageField(_lastPage, 'To page'),
                    ],
                  ),
              ],

              _sectionTitle('Image quality'),

              Row(
                children: [
                  _selectOption(
                    title: 'Normal',
                    subtitle: 'Recommended',
                    selected: _quality == PdfImageQuality.normal,
                    onTap: () {
                      setState(() {
                        _quality = PdfImageQuality.normal;
                        _results = [];
                      });
                    },
                  ),
                  const SizedBox(width: 12),
                  _selectOption(
                    title: 'High',
                    subtitle: 'More detail',
                    selected: _quality == PdfImageQuality.high,
                    onTap: () {
                      setState(() {
                        _quality = PdfImageQuality.high;
                        _results = [];
                      });
                    },
                  ),
                ],
              ),

              _sectionTitle('Output format'),

              Row(
                children: [
                  _selectOption(
                    title: 'JPG',
                    subtitle: 'Smaller files',
                    selected: _format == PdfOutputFormat.jpg,
                    onTap: () {
                      setState(() {
                        _format = PdfOutputFormat.jpg;
                        _results = [];
                      });
                    },
                  ),
                  const SizedBox(width: 12),
                  _selectOption(
                    title: 'PNG',
                    subtitle: 'Lossless format',
                    selected: _format == PdfOutputFormat.png,
                    onTap: () {
                      setState(() {
                        _format = PdfOutputFormat.png;
                        _results = [];
                      });
                    },
                  ),
                ],
              ),

              const SizedBox(height: 24),

              if (_busy) ...[
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 10),
                Text(_status, textAlign: TextAlign.center),
                const SizedBox(height: 20),
              ],

              FilledButton.icon(
                onPressed: _busy || _pdfBytes == null ? null : _convert,
                icon: const Icon(Icons.transform),
                label: Text(
                  _mode == PdfConversionMode.pages
                      ? 'Convert to ${_format.name.toUpperCase()}'
                      : 'Extract images',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),

              if (_results.isNotEmpty) _resultsSection(),

              const SizedBox(height: 26),

              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 16, color: green),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Files are processed on your device',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}
