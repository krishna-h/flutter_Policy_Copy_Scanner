import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

/// Step 3: render each PDF page to an image and run on-device ML Kit OCR.
class OcrService {
  final TextRecognizer _recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> recognizePdf(
    String path, {
    int maxPages = 5,
    void Function(int page, int total)? onProgress,
  }) async {
    final document = await PdfDocument.openFile(path);
    final tempDir = await getTemporaryDirectory();
    final buffer = StringBuffer();
    final total =
        document.pagesCount < maxPages ? document.pagesCount : maxPages;

    try {
      for (var i = 1; i <= total; i++) {
        onProgress?.call(i, total);
        final page = await document.getPage(i);
        try {
          // Render at 2x for better OCR accuracy.
          final image = await page.render(
            width: page.width * 2,
            height: page.height * 2,
            format: PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
          if (image == null) continue;

          final file = File('${tempDir.path}/ocr_page_$i.png');
          await file.writeAsBytes(image.bytes);
          final result =
              await _recognizer.processImage(InputImage.fromFilePath(file.path));
          buffer.writeln(result.text);
          await file.delete();
        } finally {
          await page.close();
        }
      }
    } finally {
      await document.close();
    }
    return buffer.toString();
  }

  void dispose() => _recognizer.close();
}
