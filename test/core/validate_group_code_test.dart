import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/utils/validators.dart';

void main() {
  const empty = 'Group code is required';
  const invalid = 'Group code must be 6 characters: A-Z and 0-9';

  test('null and empty return required message', () {
    expect(Validators.validateGroupCode(null), empty);
    expect(Validators.validateGroupCode(''), empty);
  });

  test('whitespace only returns required message', () {
    expect(Validators.validateGroupCode('   '), empty);
  });

  test('valid code returns null', () {
    expect(Validators.validateGroupCode('AB12CD'), isNull);
  });

  test('too short returns invalid message', () {
    expect(Validators.validateGroupCode('AB12C'), invalid);
  });

  test('too long returns invalid message', () {
    expect(Validators.validateGroupCode('AB12CDE'), invalid);
  });

  test('lowercase letter returns invalid message', () {
    expect(Validators.validateGroupCode('ab12cd'), invalid);
    expect(Validators.validateGroupCode('AB12Cd'), invalid);
  });

  test('special character returns invalid message', () {
    expect(Validators.validateGroupCode('AB12C!'), invalid);
  });

  test('surrounding whitespace is ignored', () {
    expect(Validators.validateGroupCode('  AB12CD \n'), isNull);
  });

  test('digits only is valid', () {
    expect(Validators.validateGroupCode('123456'), isNull);
  });

  test('non-ASCII letters and inner newline return invalid message', () {
    expect(Validators.validateGroupCode('ĄB12CD'), invalid);
    expect(Validators.validateGroupCode('AB12\nCD'), invalid);
  });

  test('regex does not accept a trailing newline', () {
    expect(RegExp(r'^[A-Z0-9]+$').hasMatch('AB12CD\n'), isFalse);
  });

  test('custom messages and length', () {
    expect(Validators.validateGroupCode('', emptyMessage: 'e'), 'e');
    expect(Validators.validateGroupCode('A', invalidMessage: 'i'), 'i');
    expect(Validators.validateGroupCode('ABCD', length: 4), isNull);
    expect(Validators.validateGroupCode('ABCD', length: 5),
        'Group code must be 5 characters: A-Z and 0-9');
  });
}
