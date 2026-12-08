import 'package:buildsmart/widgets/smart_input/monster/monster_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonsterMath.calc', () {
    test('multiplication with prices', () => expect(MonsterMath.calc('12×32.90'), 394.8));
    test('precedence', () => expect(MonsterMath.calc('2+3×4'), 14));
    test('parentheses', () => expect(MonsterMath.calc('(2+3)×4'), 20));
    test('division and minus sign variants', () {
      expect(MonsterMath.calc('10÷4'), 2.5);
      expect(MonsterMath.calc('10−4'), 6);
      expect(MonsterMath.calc('10-4'), 6);
    });
    test('calculator percent: a+b% = a×(1+b/100)', () {
      expect(MonsterMath.calc('100+18%'), 118);
      expect(MonsterMath.calc('200−10%'), 180);
    });
    test('unary minus', () => expect(MonsterMath.calc('-5+2'), -3));
    test('₪ and thousands separators are ignored', () => expect(MonsterMath.calc('₪1,000×2'), 2000));
    test('plain number is NOT an expression', () => expect(MonsterMath.calc('32.90'), isNull));
    test('garbage / unbalanced / division by zero → null, never throws', () {
      for (final s in ['abc', '2+', '(2+3', '2+3)', '5÷0', '', '×', '1..2+3']) {
        expect(MonsterMath.calc(s), isNull, reason: s);
      }
    });
  });

  group('lengths', () {
    test('inches with fractions → mm', () {
      expect(MonsterMath.parseLength('2″')!.mm, closeTo(50.8, 1e-9));
      expect(MonsterMath.parseLength('3/4″')!.mm, closeTo(19.05, 1e-9));
      expect(MonsterMath.parseLength('1 1/2″')!.mm, closeTo(38.1, 1e-9));
      expect(MonsterMath.parseLength('¾″')!.inch, .75);
    });
    test('metric units', () {
      expect(MonsterMath.parseLength('16 מ״מ')!.mm, 16);
      expect(MonsterMath.parseLength('2.5 ס״מ')!.mm, 25);
      expect(MonsterMath.parseLength('1.2 מ׳')!.mm, 1200);
    });
    test('rejects non-lengths and zero denominators', () {
      expect(MonsterMath.parseLength('abc'), isNull);
      expect(MonsterMath.parseLength('1/0″'), isNull);
      expect(MonsterMath.parseLength(''), isNull);
    });
    test('measureInfo converts both directions, consistent rounding', () {
      expect(MonsterMath.measureInfo('2"×4"'), '50.8 × 101.6 מ״מ');
      expect(MonsterMath.measureInfo('2″×4″'), '50.8 × 101.6 מ״מ'); // typographic ″ still parses
      expect(MonsterMath.measureInfo('¾″'), '19.1 מ״מ');
      expect(MonsterMath.measureInfo('16 מ״מ'), '5/8"');
      expect(MonsterMath.measureInfo('25.4 מ״מ'), '1"');
      expect(MonsterMath.measureInfo('38.1'), '1 ½"');
      expect(MonsterMath.measureInfo('2″×x'), isNull);
    });
    test('formatInch rounds to 1/16 and carries', () {
      expect(MonsterMath.formatInch(0.5), '½"');
      expect(MonsterMath.formatInch(1.999), '2"');
      expect(MonsterMath.formatInch(0.0625), '1/16"');
    });
  });

  group('phone', () {
    test('mobile', () => expect(MonsterMath.formatPhone('0541234567'), '054-123-4567'));
    test('partial', () {
      expect(MonsterMath.formatPhone('05'), '05');
      expect(MonsterMath.formatPhone('0541'), '054-1');
    });
    test('landline', () => expect(MonsterMath.formatPhone('031234567'), '03-123-4567'));
    test('+972 is normalised to 0, junk stripped, length capped', () => expect(MonsterMath.formatPhone('+972-54 123 45678999'), '054-123-4567'));
    test('over-long mobile capped', () => expect(MonsterMath.formatPhone('05412345678'), '054-123-4567'));
  });

  group('money + numbers', () {
    test('nis', () {
      expect(MonsterMath.nis(1234.5), '₪1,234.50');
      expect(MonsterMath.nis(32.9), '₪32.90');
      expect(MonsterMath.nis(-5), '-₪5.00');
    });
    test('number', () {
      expect(MonsterMath.number(60), '60');
      expect(MonsterMath.number(1234567), '1,234,567');
      expect(MonsterMath.number(2.5), '2.5');
    });
  });

  group('bidi helpers', () {
    test('isolateNumbers wraps numeric runs in LRI…PDI', () {
      expect(isolateNumbers('~ 50.8 × 101.6 מ״מ'), '~ \u206650.8 × 101.6\u2069 מ״מ');
      expect(isolateNumbers('= ₪38.82'), '= \u2066₪38.82\u2069');
    });
    test('hasHebrew', () {
      expect(hasHebrew('−1'), isFalse);
      expect(hasHebrew('מ״מ'), isTrue);
    });
  });

  group('MonsterField.fromInputType', () {
    test('maps platform input types', () {
      expect(MonsterField.fromInputType(TextInputType.phone), MonsterField.phone);
      expect(MonsterField.fromInputType(TextInputType.number), MonsterField.qty);
      expect(MonsterField.fromInputType(const TextInputType.numberWithOptions(decimal: true)), MonsterField.price);
      expect(MonsterField.fromInputType(TextInputType.text), MonsterField.text);
      expect(MonsterField.fromInputType(null), MonsterField.text);
    });
  });
}

