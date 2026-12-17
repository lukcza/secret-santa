import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  group('Validators.validateWishlistItem', () {
    test('null returns default empty message', () {
      expect(Validators.validateWishlistItem(null), 'Item is required');
    });

    test('empty string returns empty message', () {
      expect(Validators.validateWishlistItem(''), 'Item is required');
    });

    test('whitespace only returns empty message', () {
      expect(Validators.validateWishlistItem('   \t '), 'Item is required');
    });

    test('custom messages are used', () {
      expect(Validators.validateWishlistItem('', emptyMessage: 'x'), 'x');
      expect(
        Validators.validateWishlistItem(
          'abc',
          maxLength: 2,
          tooLongMessage: 'y',
        ),
        'y',
      );
    });

    test('60 characters is valid', () {
      expect(Validators.validateWishlistItem('a' * 60), isNull);
    });

    test('61 characters is too long', () {
      expect(
        Validators.validateWishlistItem('a' * 61),
        'Item must be at most 60 characters',
      );
    });

    test('custom maxLength appears in message', () {
      expect(
        Validators.validateWishlistItem('abcd', maxLength: 3),
        'Item must be at most 3 characters',
      );
    });

    test('surrounding whitespace is not counted', () {
      expect(Validators.validateWishlistItem('  ${'a' * 60}  '), isNull);
      expect(Validators.validateWishlistItem('  ${'a' * 61}  '), isNotNull);
    });
  });
}
