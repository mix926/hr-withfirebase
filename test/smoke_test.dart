import 'package:flutter_test/flutter_test.dart';

import 'package:hr_withfirebase/app/app.dart';
import 'package:hr_withfirebase/main.dart' as m;

void main() {
  test('app entry points compile', () {
    expect(m.main, isA<Function>());
    expect(HRApp, isNotNull);
  });
}
