import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  group('Validators.validateName', () {
    test('empty name returns required message', () {
      expect(Validators.validateName(''), 'Name is required');
      expect(Validators.validateName(null), 'Name is required');
      expect(Validators.validateName('   '), 'Name is required');
    });

    test('too short name fails', () {
      expect(
        Validators.validateName('a'),
        'Name must be at least 2 characters',
      );
    });

    test('40 characters passes', () {
      expect(Validators.validateName('a' * 40), isNull);
    });

    test('41 characters fails', () {
      expect(
        Validators.validateName('a' * 41),
        'Name must be at most 40 characters',
      );
    });

    test('surrounding whitespace is not counted', () {
      expect(Validators.validateName('  ${'a' * 40}  '), isNull);
    });

    test('custom maxLength and message', () {
      expect(
        Validators.validateName('abcdef', maxLength: 5),
        'Name must be at most 5 characters',
      );
      expect(
        Validators.validateName('abcdef', maxLength: 5, tooLongMessage: 'long'),
        'long',
      );
    });

    test('min length is checked before max length', () {
      expect(
        Validators.validateName('abc', minLength: 5, maxLength: 2),
        'Name must be at least 5 characters',
      );
    });
  });
}
