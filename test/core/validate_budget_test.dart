import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  group('Validators.validateBudget', () {
    test('returns required message for null, empty and whitespace', () {
      expect(Validators.validateBudget(null), 'Budget is required');
      expect(Validators.validateBudget(''), 'Budget is required');
      expect(Validators.validateBudget('   '), 'Budget is required');
    });

    test('returns invalid number message for non-numeric input', () {
      expect(Validators.validateBudget('abc'), 'Enter a valid number');
      expect(Validators.validateBudget('12abc'), 'Enter a valid number');
      expect(Validators.validateBudget('1.2.3'), 'Enter a valid number');
      expect(Validators.validateBudget('1e3'), 'Enter a valid number');
      expect(Validators.validateBudget('0x10'), 'Enter a valid number');
      expect(Validators.validateBudget('1,000.50'), 'Enter a valid number');
      expect(Validators.validateBudget('NaN'), 'Enter a valid number');
      expect(Validators.validateBudget('Infinity'), 'Enter a valid number');
    });

    test('returns too-low message below min', () {
      expect(Validators.validateBudget('0'), 'Budget must be at least 1.0');
      expect(Validators.validateBudget('0.99'), 'Budget must be at least 1.0');
      expect(Validators.validateBudget('-5'), 'Budget must be at least 1.0');
      expect(
        Validators.validateBudget('5', min: 10),
        'Budget must be at least 10.0',
      );
    });

    test('returns too-high message above max', () {
      expect(
        Validators.validateBudget('10000.01'),
        'Budget must be at most 10000.0',
      );
      expect(
        Validators.validateBudget('500', max: 100),
        'Budget must be at most 100.0',
      );
    });

    test('accepts values on the boundaries', () {
      expect(Validators.validateBudget('1'), isNull);
      expect(Validators.validateBudget('10000'), isNull);
      expect(Validators.validateBudget('10', min: 10, max: 20), isNull);
      expect(Validators.validateBudget('20', min: 10, max: 20), isNull);
    });

    test('accepts valid values, trimming whitespace', () {
      expect(Validators.validateBudget('50'), isNull);
      expect(Validators.validateBudget('  50  '), isNull);
    });

    test('treats comma as decimal separator', () {
      expect(Validators.validateBudget('12,5'), isNull);
      expect(Validators.validateBudget('1,0'), isNull);
      expect(Validators.validateBudget('0,5'), 'Budget must be at least 1.0');
      expect(
        Validators.validateBudget('10000,5'),
        'Budget must be at most 10000.0',
      );
    });

    test('documents accepted and rejected plain decimal forms', () {
      expect(Validators.validateBudget('.5'), 'Budget must be at least 1.0');
      expect(Validators.validateBudget('5.'), isNull);
      expect(Validators.validateBudget('-0'), 'Budget must be at least 1.0');
      expect(Validators.validateBudget('+5'), 'Enter a valid number');
      // Comma is always a decimal separator, so '1,000' means 1.0.
      expect(Validators.validateBudget('1,000'), isNull);
      expect(Validators.validateBudget('0,500'), 'Budget must be at least 1.0');
    });
  });
}
