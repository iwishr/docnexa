import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:pdf_manipulator/pdf_manipulator.dart' as pm;

import 'image_service.dart';

enum PdfConversionMode { pages, extractImages }

enum PdfImageQuality { normal, high }

enum PdfOutputFormat { jpg, png }

typedef PdfPreview = ({int pageCount, Uint8List thumbnail});

typedef PdfExportImage = ({String name, Uint8List bytes});

class PdfRenderService {
  static const int maxFileSize = 25 * 1024 * 1024;
  static const int maxOutputSize = 30 * 1024 * 1024;
  static const int maxImages = 30;
  static const int maxPages = 30;

  static pm.PdfInput _input(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('The PDF file is empty.');
    }

    if (bytes.length > maxFileSize) {
      throw const FormatException('Please select a PDF smaller than 25 MB.');
    }

    return pm.PdfInput(pm.MemorySource(bytes));
  }

  static Future<PdfPreview> inspectPdf(Uint8List bytes) async {
    final pdf = pm.Pdf();

    try {
      return await pdf.read(_input(bytes), (doc) async {
        if (doc.pageCount == 0) {
          throw const FormatException('This PDF has no pages.');
        }

        final preview = await doc.bitmap(
          0,
          size: const pm.PdfRenderSize.fit(maxWidth: 720, maxHeight: 720),
          format: pm.PdfRenderFormat.png,
        );

        return (pageCount: doc.pageCount, thumbnail: preview.bytes);
      });
    } finally {
      await pdf.dispose();
    }
  }

  static Future<List<PdfExportImage>> convert({
    required Uint8List pdfBytes,
    required PdfConversionMode mode,
    required PdfImageQuality quality,
    required PdfOutputFormat format,
    required int firstPage,
    required int lastPage,
    void Function(int completed, int total)? onProgress,
  }) async {
    final pdf = pm.Pdf();

    final results = <PdfExportImage>[];
    var outputSize = 0;

    final highQuality = quality == PdfImageQuality.high;
    final maxDimension = highQuality ? 3000 : 1600;
    final jpegQuality = highQuality ? 96 : 85;

    final extension = format == PdfOutputFormat.jpg ? 'jpg' : 'png';

    Future<void> addImage(Uint8List bytes, String name) async {
      if (results.length >= maxImages) {
        throw const FormatException(
          'Too many images. Select a smaller page range.',
        );
      }

      final converted = await compute(compressImage, (
        bytes: bytes,
        quality: jpegQuality,
        maxDimension: maxDimension,
        format: format == PdfOutputFormat.jpg
            ? ImageOutputFormat.jpg
            : ImageOutputFormat.png,
      ));

      outputSize += converted.bytes.length;

      if (outputSize > maxOutputSize) {
        throw const FormatException(
          'Output is too large. Try normal quality or fewer pages.',
        );
      }

      results.add((name: '$name.$extension', bytes: converted.bytes));
    }

    try {
      await pdf.read(_input(pdfBytes), (doc) async {
        if (firstPage < 1 || lastPage < firstPage || lastPage > doc.pageCount) {
          throw const FormatException('Invalid page range.');
        }

        final totalPages = lastPage - firstPage + 1;

        if (totalPages > maxPages) {
          throw const FormatException(
            'Select a maximum of 30 pages per conversion.',
          );
        }

        if (mode == PdfConversionMode.pages) {
          for (var page = firstPage; page <= lastPage; page++) {
            final bitmap = await doc.bitmap(
              page - 1,
              size: pm.PdfRenderSize.fit(
                maxWidth: maxDimension,
                maxHeight: maxDimension,
              ),
              format: pm.PdfRenderFormat.png,
            );

            final number = page.toString().padLeft(3, '0');

            await addImage(bitmap.bytes, 'page_$number');

            onProgress?.call(page - firstPage + 1, totalPages);
          }
        } else {
          final sinks = <_LimitedImageSink>[];
          final budget = _ExtractionBudget();

          await doc.extractImages((info) {
            if (sinks.length >= maxImages) {
              throw const FormatException(
                'This range contains too many embedded images.',
              );
            }

            if (info.width <= 0 ||
                info.height <= 0 ||
                info.width * info.height > 20000000) {
              throw const FormatException(
                'An embedded image exceeds the supported size.',
              );
            }

            final sink = _LimitedImageSink(page: info.page + 1, budget: budget);

            sinks.add(sink);
            return sink;
          }, pages: pm.PdfPages.range(firstPage - 1, lastPage));

          if (sinks.isEmpty) {
            throw const FormatException(
              'No embedded images were found. '
              'Try Convert PDF pages instead.',
            );
          }

          for (var i = 0; i < sinks.length; i++) {
            final sink = sinks[i];

            final page = sink.page.toString().padLeft(3, '0');
            final number = (i + 1).toString().padLeft(3, '0');

            try {
              await addImage(sink.takeBytes(), 'page_${page}_image_$number');
            } on FormatException {
              rethrow;
            } catch (_) {
              throw const FormatException(
                'Unable to decode an embedded image. '
                'Try converting complete PDF pages instead.',
              );
            }

            onProgress?.call(i + 1, sinks.length);
          }
        }
      });

      return results;
    } finally {
      await pdf.dispose();
    }
  }
}

class _ExtractionBudget {
  int used = 0;

  static const int limit = 40 * 1024 * 1024;
}

class _LimitedImageSink implements pm.DataSink {
  _LimitedImageSink({required this.page, required this.budget});

  final int page;
  final _ExtractionBudget budget;

  final BytesBuilder _builder = BytesBuilder(copy: true);

  @override
  void write(Uint8List chunk) {
    if (_builder.length + chunk.length > 20 * 1024 * 1024 ||
        budget.used + chunk.length > _ExtractionBudget.limit) {
      throw const FormatException(
        'Extracted images exceed the safe processing limit.',
      );
    }

    budget.used += chunk.length;
    _builder.add(chunk);
  }

  @override
  void abort(Object reason) {
    _builder.clear();
  }

  @override
  void close() {}

  Uint8List takeBytes() => _builder.takeBytes();
}

Uint8List buildPdfImagesZip(List<PdfExportImage> images) {
  final archive = Archive();

  for (final image in images) {
    archive.addFile(ArchiveFile(image.name, image.bytes.length, image.bytes));
  }

  return ZipEncoder().encodeBytes(archive);
}
