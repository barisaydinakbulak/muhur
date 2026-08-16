import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/share_intent_service.dart';

void main() {
  test('isSupportedShareMimeType PDF ve image/* için true döner', () {
    expect(isSupportedShareMimeType('application/pdf'), isTrue);
    expect(isSupportedShareMimeType('image/jpeg'), isTrue);
    expect(isSupportedShareMimeType('image/png'), isTrue);
  });

  test('isSupportedShareMimeType desteklenmeyen/null türlerde false döner', () {
    expect(isSupportedShareMimeType('text/plain'), isFalse);
    expect(isSupportedShareMimeType('video/mp4'), isFalse);
    expect(isSupportedShareMimeType('application/msword'), isFalse);
    expect(isSupportedShareMimeType(null), isFalse);
  });
}
