import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:muhur/utils/image_compression.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('compress_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('uzun kenarı sınırı aşan görüntüyü küçültür ve JPEG üretir', () async {
    final original = img.Image(width: 3000, height: 1500);
    img.fill(original, color: img.ColorRgb8(200, 50, 50));
    final inputFile = File('${tempDir.path}/big.png')
      ..writeAsBytesSync(img.encodePng(original));

    final output = await compressReceiptImage(
      inputFile,
      maxLongEdge: 1568,
      quality: 80,
    );

    expect(output.path, endsWith('.jpg'));
    final decoded = img.decodeImage(output.readAsBytesSync());
    expect(decoded, isNotNull);
    expect(decoded!.width, 1568);
    expect(decoded.height, lessThanOrEqualTo(1568));
    // En-boy oranı korunmuş olmalı (3000x1500 -> 2:1).
    expect(decoded.height, closeTo(784, 2));
  });

  test(
    'dikey görüntüde uzun kenar yükseklik olduğunda ona göre küçültür',
    () async {
      final original = img.Image(width: 1000, height: 4000);
      img.fill(original, color: img.ColorRgb8(10, 10, 200));
      final inputFile = File('${tempDir.path}/tall.png')
        ..writeAsBytesSync(img.encodePng(original));

      final output = await compressReceiptImage(inputFile, maxLongEdge: 1568);

      final decoded = img.decodeImage(output.readAsBytesSync())!;
      expect(decoded.height, 1568);
      expect(decoded.width, lessThanOrEqualTo(1568));
    },
  );

  test(
    'sınırın altındaki görüntü büyütülmez, yine de JPEG olarak yazılır',
    () async {
      final original = img.Image(width: 400, height: 300);
      img.fill(original, color: img.ColorRgb8(10, 10, 10));
      final inputFile = File('${tempDir.path}/small.png')
        ..writeAsBytesSync(img.encodePng(original));

      final output = await compressReceiptImage(inputFile);

      expect(output.path, endsWith('.jpg'));
      final decoded = img.decodeImage(output.readAsBytesSync())!;
      expect(decoded.width, 400);
      expect(decoded.height, 300);
    },
  );

  test('çözülemeyen dosya orijinal olarak döner', () async {
    final inputFile = File('${tempDir.path}/not-an-image.bin')
      ..writeAsBytesSync([1, 2, 3, 4]);

    final output = await compressReceiptImage(inputFile);

    expect(output.path, inputFile.path);
  });
}
