import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  group('Validators.validateName', () {
    test('empty name returns required message', () {
      expect(Validators.validateName(''), 'Name is required');
      expect(Validators.validateName('   '), 'Name is required');
      expect(Validators.validateName(null), 'Name is required');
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

    test('41 characters fails with default message', () {
      expect(
        Validators.validateName('a' * 41),
        'Name must be at most 40 characters',
      );
    });

    test('custom maxLength and tooLongMessage', () {
      expect(
        Validators.validateName('abcdef', maxLength: 5),
        'Name must be at most 5 characters',
      );
      expect(
        Validators.validateName(
          'abcdef',
          maxLength: 5,
          tooLongMessage: 'too long',
        ),
        'too long',
      );
    });

    test('surrounding whitespace does not count toward limit', () {
      expect(Validators.validateName('  ${'a' * 40}  '), isNull);
      expect(
        Validators.validateName('  ${'a' * 41}  '),
        'Name must be at most 40 characters',
      );
    });
  });
}
