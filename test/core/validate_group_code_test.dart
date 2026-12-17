import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  const empty = 'Group code is required';
  const invalid = 'Group code must be 6 characters: A-Z and 0-9';

  test('null returns empty message', () {
    expect(Validators.validateGroupCode(null), empty);
  });
  test('empty returns empty message', () {
    expect(Validators.validateGroupCode(''), empty);
  });
  test('whitespace only returns empty message', () {
    expect(Validators.validateGroupCode('   '), empty);
  });
  test('valid code returns null', () {
    expect(Validators.validateGroupCode('AB12CD'), isNull);
  });
  test('too short', () {
    expect(Validators.validateGroupCode('AB12C'), invalid);
  });
  test('too long', () {
    expect(Validators.validateGroupCode('AB12CDE'), invalid);
  });
  test('lowercase letter is invalid', () {
    expect(Validators.validateGroupCode('ab12cd'), invalid);
    expect(Validators.validateGroupCode('AB12Cd'), invalid);
  });
  test('special character is invalid', () {
    expect(Validators.validateGroupCode('AB12C!'), invalid);
  });
  test('inner whitespace and non-ASCII letters are invalid', () {
    expect(Validators.validateGroupCode('AB 2CD'), invalid);
    expect(Validators.validateGroupCode('ĄB12CD'), invalid);
  });
  test('surrounding whitespace is trimmed', () {
    expect(Validators.validateGroupCode('  AB12CD \n'), isNull);
  });
  test('custom messages and length', () {
    expect(Validators.validateGroupCode('', emptyMessage: 'e'), 'e');
    expect(Validators.validateGroupCode('A', invalidMessage: 'i'), 'i');
    expect(Validators.validateGroupCode('ABCD', length: 4), isNull);
    expect(Validators.validateGroupCode('ABC', length: 4),
        'Group code must be 4 characters: A-Z and 0-9');
  });
}
