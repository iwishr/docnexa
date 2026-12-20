import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'pdf_service.dart';

enum ImageOutputFormat { jpg, png }

typedef CompressionJob = ({
  Uint8List bytes,
  int quality,
  int maxDimension,
  ImageOutputFormat format,
});

typedef CompressionResult = ({Uint8List bytes, int width, int height});

CompressionResult compressImage(CompressionJob job) {
  final inspected = inspectImage(job.bytes);
  final decoded = inspected.decoder.decodeFrame(0);

  if (decoded == null) {
    throw const FormatException('Unable to decode selected image.');
  }

  var image = img.bakeOrientation(decoded);

  if (job.maxDimension > 0 &&
      (image.width > job.maxDimension || image.height > job.maxDimension)) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: job.maxDimension,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: job.maxDimension,
            interpolation: img.Interpolation.average,
          );
  }

  late Uint8List output;

  if (job.format == ImageOutputFormat.jpg) {
    final cleanImage = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 3,
    );

    img.fill(cleanImage, color: img.ColorRgb8(255, 255, 255));

    img.compositeImage(cleanImage, image);

    output = img.encodeJpg(cleanImage, quality: job.quality);
  } else {
    final cleanImage = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 4,
    );

    img.compositeImage(cleanImage, image, blend: img.BlendMode.direct);

    output = img.encodePng(cleanImage, level: 6);
  }

  return (bytes: output, width: image.width, height: image.height);
}
