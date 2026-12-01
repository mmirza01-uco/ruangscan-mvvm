import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/units.dart';

void main() {
  group('checkMeters', () {
    test('comma and dot both accepted, rounded to the centimetre', () {
      expect(checkMeters('7,2').mm, 7200);
      expect(checkMeters('7.2').mm, 7200);
      expect(checkMeters(' 8,004 ').mm, 8000);
    });

    test('empty and unreadable are blocking errors', () {
      expect(checkMeters('').error, 'Wajib diisi.');
      expect(checkMeters('7,2,1').error, isNotNull);
      expect(checkMeters('abc').error, isNotNull);
    });

    test('range 0,50 to 100 m', () {
      expect(checkMeters('0,3').error, 'Minimal 0,50 m');
      expect(checkMeters('0,5').ok, isTrue);
      expect(checkMeters('100').ok, isTrue);
      expect(checkMeters('101').error, 'Maksimal 100 m');
    });

    test('odd numbers get a suggestion but stay usable (S08)', () {
      final c = checkMeters('72');
      expect(c.ok, isTrue);
      expect(c.suggestionMm, 7200);
      final cm = checkMeters('720'); // typed centimetres
      expect(cm.ok, isFalse);
      expect(cm.suggestionMm, 7200);
      expect(checkMeters('8').suggestionMm, isNull);
    });
  });

  test('formatting uses a comma', () {
    expect(formatMeters(7200), '7,20 m');
    expect(formatArea(57.6e6), '57,60 m²');
    expect(fieldText(3200), '3,20');
  });
}
