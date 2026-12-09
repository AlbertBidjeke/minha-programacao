import 'package:flutter_test/flutter_test.dart';
import 'package:minha_programacao/update.dart';

void main() {
  test('compara versões', () {
    expect(isNewer('v1.2.0', '1.1.0'), isTrue);
    expect(isNewer('v1.10.0', '1.9.3'), isTrue);
    expect(isNewer('1.2.0', '1.2.0'), isFalse);
    expect(isNewer('v1.1.9', '1.2.0'), isFalse);
    expect(isNewer('v2.0', '1.9.9'), isTrue);
  });
}
