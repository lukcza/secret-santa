import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  const emptyMsg = 'Number of participants is required';
  const invalidMsg = 'Enter a whole number from 3 to 50';

  group('Validators.validateParticipantCount', () {
    test('null, empty and whitespace return empty message', () {
      expect(Validators.validateParticipantCount(null), emptyMsg);
      expect(Validators.validateParticipantCount(''), emptyMsg);
      expect(Validators.validateParticipantCount('   '), emptyMsg);
    });

    test('boundaries 3 and 50 pass', () {
      expect(Validators.validateParticipantCount('3'), isNull);
      expect(Validators.validateParticipantCount('50'), isNull);
    });

    test('2 and 51 fail', () {
      expect(Validators.validateParticipantCount('2'), invalidMsg);
      expect(Validators.validateParticipantCount('51'), invalidMsg);
    });

    test('non-numeric, decimal and negative fail', () {
      expect(Validators.validateParticipantCount('abc'), invalidMsg);
      expect(Validators.validateParticipantCount('4.5'), invalidMsg);
      expect(Validators.validateParticipantCount('-5'), invalidMsg);
      expect(Validators.validateParticipantCount('0x10'), invalidMsg);
      expect(Validators.validateParticipantCount('+5'), invalidMsg);
    });

    test('surrounding spaces are trimmed', () {
      expect(Validators.validateParticipantCount('  10  '), isNull);
    });

    test('custom messages and range', () {
      expect(
        Validators.validateParticipantCount('', emptyMessage: 'e'),
        'e',
      );
      expect(
        Validators.validateParticipantCount('9', invalidMessage: 'i', max: 8),
        'i',
      );
      expect(
        Validators.validateParticipantCount('9', min: 5, max: 8),
        'Enter a whole number from 5 to 8',
      );
    });
  });
}
