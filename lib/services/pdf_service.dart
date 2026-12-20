import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum PdfQuality { high, balanced, small }

enum PdfPaperSize { a4, a3, letter, imageFit }

enum PdfOrientation { automatic, portrait, landscape }

typedef PdfInput = ({Uint8List bytes, int turns});

typedef PdfJob = ({
  List<PdfInput> images,
  PdfQuality quality,
  PdfPaperSize paperSize,
  PdfOrientation orientation,
  double margin,
});

const int maxImagePixels = 20000000;

({img.Decoder decoder, img.DecodeInfo info}) inspectImage(Uint8List bytes) {
  final decoder = img.findDecoderForData(bytes);

  if (decoder == null ||
      (decoder is! img.JpegDecoder && decoder is! img.PngDecoder)) {
    throw const FormatException('Only valid JPG and PNG images are supported.');
  }

  final info = decoder.startDecode(bytes);

  if (info == null || info.width <= 0 || info.height <= 0) {
    throw const FormatException('Invalid image.');
  }

  if (info.width * info.height > maxImagePixels) {
    throw const FormatException('Image exceeds the 20 megapixel limit.');
  }

  return (decoder: decoder, info: info);
}

bool validatePdfImage(Uint8List bytes) {
  inspectImage(bytes);
  return true;
}

int getMaxDimension(PdfQuality quality) {
  return switch (quality) {
    PdfQuality.high => 3508,
    PdfQuality.balanced => 2400,
    PdfQuality.small => 1600,
  };
}

int getJpegQuality(PdfQuality quality) {
  return switch (quality) {
    PdfQuality.high => 92,
    PdfQuality.balanced => 82,
    PdfQuality.small => 65,
  };
}

Future<Uint8List> generateImagePdf(PdfJob job) async {
  if (job.images.isEmpty) {
    throw const FormatException('No images selected.');
  }

  final document = pw.Document();

  for (final input in job.images) {
    final inspected = inspectImage(input.bytes);
    final decoded = inspected.decoder.decodeFrame(0);

    if (decoded == null) {
      throw const FormatException('Unable to decode image.');
    }

    var image = img.bakeOrientation(decoded);

    if (input.turns % 4 != 0) {
      image = img.copyRotate(image, angle: (input.turns % 4) * 90);
    }

    final originalWidth = image.width;
    final originalHeight = image.height;

    final maxDimension = getMaxDimension(job.quality);

    if (image.width > maxDimension || image.height > maxDimension) {
      image = image.width >= image.height
          ? img.copyResize(
              image,
              width: maxDimension,
              interpolation: img.Interpolation.average,
            )
          : img.copyResize(
              image,
              height: maxDimension,
              interpolation: img.Interpolation.average,
            );
    }

    // Flatten transparent images onto a white background.
    // Creating a new image also avoids copying EXIF metadata.
    final cleanImage = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 3,
    );

    img.fill(cleanImage, color: img.ColorRgb8(255, 255, 255));

    img.compositeImage(cleanImage, image);

    final compressedBytes = img.encodeJpg(
      cleanImage,
      quality: getJpegQuality(job.quality),
    );

    final pdfImage = pw.MemoryImage(compressedBytes);

    PdfPageFormat format;

    switch (job.paperSize) {
      case PdfPaperSize.a4:
        format = PdfPageFormat.a4;
        break;

      case PdfPaperSize.a3:
        format = PdfPageFormat.a3;
        break;

      case PdfPaperSize.letter:
        format = PdfPageFormat.letter;
        break;

      case PdfPaperSize.imageFit:
        format = PdfPageFormat(
          originalWidth * 72 / 200 + job.margin * 2,
          originalHeight * 72 / 200 + job.margin * 2,
        );
        break;
    }

    if (job.paperSize != PdfPaperSize.imageFit) {
      switch (job.orientation) {
        case PdfOrientation.automatic:
          format = image.width > image.height
              ? format.landscape
              : format.portrait;
          break;

        case PdfOrientation.portrait:
          format = format.portrait;
          break;

        case PdfOrientation.landscape:
          format = format.landscape;
          break;
      }
    }

    document.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.all(job.margin),
        build: (context) =>
            pw.Center(child: pw.Image(pdfImage, fit: pw.BoxFit.contain)),
      ),
    );
  }

  return document.save();
}
