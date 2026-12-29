const questions = {
  "Q1": "What was the name of your first pet?",
  "Q2": "Who was your best friend in elementary school?",
  "Q3": "Who was your favorite teacher in high school?",
  "Q4": "What is your mother's maiden first name?",
  "Q5": "What street did you live on in Grade 1?",
  "Q6": "What was the first song you learned by heart?",
  "Q7": "What was the name of your elementary school?",
  "Q8": "What dish did you cook for the first time?",
};
const profile = {
  'id_number': 'ID number (1234-5678)',
  'first_name': 'First name',
  'middle_name': 'Middle name',
  'family_name': 'Family name',
  'name_extension': 'Name extension',
  'other_extension': 'Other extension',
  'birthdate': 'Birthdate',
  'street': 'Street or purok',
  'barangay': 'Barangay',
  'city': 'Municipality or city',
  'province': 'Province',
  'country': 'Country',
  'zip_code': 'ZIP code',
  'contact_number': 'Contact number',
};
const renterFields = {
  'preferredRentalType': 'Rental type',
  'preferredRentalArea': 'Preferred area',
  'monthlyBudget': 'Monthly budget (PHP)',
  'targetMoveInDate': 'Target move-in date',
};
const ownerFields = {
  'primaryPropertyType': 'Property type',
  'primaryPropertyArea': 'Property area',
  'expectedRent': 'Expected rent (PHP)',
  'expectedAvailableDate': 'Available from',
};
const credentials = {
  'email': 'Email address',
  'username': 'Username',
  'password': 'Password',
  'confirm_password': 'Confirm password',
};
const options = {
  'name_extension': ['Jr.', 'Sr.', 'Other'],
  'other_extension': ['I', 'II', 'III', 'IV', 'IX', 'X'],
  'preferredRentalType': ['shared', 'private', 'either'],
  'primaryPropertyType': ['dormitory', 'boarding-house', 'apartment', 'room'],
};
bool optional(String key) =>
    ['middle_name', 'name_extension', 'contact_number'].contains(key) ||
    renterFields.containsKey(key) ||
    ownerFields.containsKey(key);

String? validateField(String key, String v, Map<String, String> data) {
  if (v.isEmpty) return optional(key) ? null : 'Required';
  bool matches(String pattern) => RegExp(pattern, unicode: true).hasMatch(v);
  if (key.startsWith('security_question')) {
    if (!questions.containsKey(v) ||
        data.entries.any(
          (e) =>
              e.key.startsWith('security_question') &&
              e.key != key &&
              e.value == v,
        )) {
      return 'Choose three different questions';
    }
  } else if (key.startsWith('security_answer')) {
    if (v.length < 2 || v.length > 50 || !matches(r'^[\p{L}]+( [\p{L}]+)*$')) {
      return 'Use 2-50 letters with single spaces';
    }
  } else if (key == 'id_number') {
    if (!matches(r'^\d{4}-\d{4}$')) return 'Use 1234-5678';
  } else if (key == 'zip_code') {
    if (!matches(r'^\d{4}$')) return 'Enter four digits';
  } else if (key == 'email') {
    if (v.length > 100 || !matches(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')) {
      return 'Enter a valid email address';
    }
  } else if (key == 'username') {
    if (!matches(r'^[a-zA-Z][a-zA-Z0-9]{5,19}$')) {
      return '6-20 letters or digits, starting with a letter';
    }
  } else if (key == 'password') {
    final name = data['username'] ?? '';
    if (v.length < 8 ||
        v.length > 64 ||
        [r'[A-Z]', r'[a-z]', r'\d', r'[^\p{L}\p{N}\s]'].where(matches).length <
            3 ||
        (name.isNotEmpty && v.toLowerCase().contains(name.toLowerCase()))) {
      return 'Use 8-64 characters, three character groups and no username';
    }
  } else if (key == 'confirm_password') {
    if (v != data['password']) return 'Passwords must match';
  } else if (key == 'contact_number') {
    if (!matches(r'^\+?[0-9][0-9() .-]{5,24}$') ||
        !RegExp(r'^\d{7,15}$').hasMatch(v.replaceAll(RegExp(r'\D'), ''))) {
      return 'Enter 7-15 digits';
    }
  } else if (key == 'street') {
    if (v.length < 3 ||
        v.length > 50 ||
        !matches(r'^[\p{L}\p{N}]+( [\p{L}\p{N}]+)*$')) {
      return 'Use 3-50 letters, digits and single spaces';
    }
  } else if (key == 'monthlyBudget' || key == 'expectedRent') {
    if (!matches(r'^\d{1,10}(\.\d{1,2})?$') || double.parse(v) <= 0) {
      return 'Enter a positive amount with up to two decimal places';
    }
  } else if (key.endsWith('Area')) {
    if (v.length < 3 ||
        v.length > 100 ||
        v.trim() != v ||
        v.contains('  ') ||
        !matches(r"[\p{L}]") ||
        !matches(r"^[\p{L}\p{N} .,'-]+$")) {
      return 'Enter a valid area (3-100 characters)';
    }
  } else if (key == 'birthdate' || key.endsWith('Date')) {
    final d = DateTime.tryParse(v);
    final today = DateTime.now();
    if (d == null || d.toIso8601String().split('T').first != v) {
      return 'Choose a valid date';
    }
    if (key == 'birthdate') {
      if (DateTime(d.year + 18, d.month, d.day).isAfter(today)) {
        return 'You must be at least 18';
      }
    } else if (d.isBefore(DateTime(today.year, today.month, today.day))) {
      return 'Choose today or later';
    }
  } else if (options.containsKey(key)) {
    if (!options[key]!.contains(v)) return 'Choose a valid option';
  } else if (profile.containsKey(key)) {
    if (v.length < 2 ||
        v.length > (key == 'country' ? 100 : 50) ||
        !matches(r'^\p{Lu}\p{Ll}*( \p{Lu}\p{Ll}*)*$') ||
        v.toUpperCase() == v ||
        RegExp(
          r'(\p{L})\1\1',
          unicode: true,
          caseSensitive: false,
        ).hasMatch(v)) {
      return 'Use title case and single spaces';
    }
  }
  return null;
}

Map<String, dynamic> registrationBody(
  Map<String, String> data,
  bool owner,
  bool consent,
  String token,
) {
  if (!consent || token.isEmpty) {
    throw StateError('Consent and CAPTCHA required');
  }
  return {
    'role': owner ? 'property_owner' : 'renter',
    for (final key in [
      ...profile.keys,
      ...credentials.keys,
      ...(owner ? ownerFields : renterFields).keys,
    ])
      key:
          (key == 'other_extension' && data['name_extension'] != 'Other') ||
              (data[key] ?? '').isEmpty
          ? null
          : data[key],
    for (int i = 1; i <= 3; i++) ...{
      'security_question_$i': data['security_question_$i'],
      'security_answer_$i': data['security_answer_$i'],
    },
    'privacy_consent': consent,
    'captchaToken': token,
    'website': data['website'] ?? '',
  };
}
