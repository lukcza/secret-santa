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
      expect(Validators.validateBudget('1.2.3'), 'Enter a valid number');
      expect(Validators.validateBudget('NaN'), 'Enter a valid number');
      expect(Validators.validateBudget('Infinity'), 'Enter a valid number');
    });

    test('accepts valid values, including decimal comma and whitespace', () {
      expect(Validators.validateBudget('50'), isNull);
      expect(Validators.validateBudget('  50.5  '), isNull);
      expect(Validators.validateBudget('50,5'), isNull);
    });

    test('min boundary is inclusive', () {
      expect(Validators.validateBudget('1'), isNull);
      expect(Validators.validateBudget('0.99'), 'Budget must be at least 1.0');
      expect(Validators.validateBudget('0,5'), 'Budget must be at least 1.0');
      expect(Validators.validateBudget('-5'), 'Budget must be at least 1.0');
    });

    test('max boundary is inclusive', () {
      expect(Validators.validateBudget('10000'), isNull);
      expect(
        Validators.validateBudget('10000.01'),
        'Budget must be at most 10000.0',
      );
      expect(
        Validators.validateBudget('10000,5'),
        'Budget must be at most 10000.0',
      );
    });

    test('respects custom min and max', () {
      expect(Validators.validateBudget('5', min: 5, max: 20), isNull);
      expect(Validators.validateBudget('20', min: 5, max: 20), isNull);
      expect(
        Validators.validateBudget('4.9', min: 5, max: 20),
        'Budget must be at least 5.0',
      );
      expect(
        Validators.validateBudget('21', min: 5, max: 20),
        'Budget must be at most 20.0',
      );
    });
  });
}
