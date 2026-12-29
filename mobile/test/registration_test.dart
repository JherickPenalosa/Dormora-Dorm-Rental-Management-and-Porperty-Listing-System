import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/registration_fields.dart';

void main() {
  test('Registration includes only the selected role fields', () {
    const data = {
      'monthlyBudget': '3500',
      'expectedRent': '5600',
      'other_extension': 'III',
    };
    final renter = registrationBody(data, false, true, 'test');
    expect(renter['role'], 'renter');
    expect(renter['monthlyBudget'], '3500');
    expect(renter.containsKey('expectedRent'), isFalse);
    expect(renter['privacy_consent'], isTrue);
    expect(renter['other_extension'], isNull);
    final owner = registrationBody(data, true, true, 'test');
    expect(owner['role'], 'property_owner');
    expect(owner['expectedRent'], '5600');
    expect(owner.containsKey('monthlyBudget'), isFalse);
    expect(owner['captchaToken'], 'test');
  });
  test('Consent and CAPTCHA are required', () {
    expect(() => registrationBody({}, false, false, 'test'), throwsStateError);
    expect(() => registrationBody({}, true, true, ''), throwsStateError);
  });
  test('Rejects invalid profile and recovery details', () {
    expect(validateField('birthdate', '2020-03-01', {}), isNotNull);
    expect(validateField('birthdate', '1990-03-01', {}), isNull);
    expect(validateField('id_number', 'bad', {}), isNotNull);
    expect(
      validateField('security_question_2', 'Q1', {'security_question_1': 'Q1'}),
      isNotNull,
    );
    expect(
      validateField('confirm_password', 'different', {'password': 'original'}),
      isNotNull,
    );
  });
}
