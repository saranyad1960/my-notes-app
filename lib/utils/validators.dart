import 'package:flutter/services.dart';

class Validators {
  Validators._();

  static final _email = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)*\.[A-Za-z]{2,}$',
  );
  static final _phone = RegExp(r'^\d{10}$');

  /// The backend stores at most 150 characters.
  static final nameFormatters = <TextInputFormatter>[
    LengthLimitingTextInputFormatter(150),
  ];

  static String? name(String? v) =>
      (v?.trim() ?? '').isEmpty ? 'Enter your name' : null;

  /// Blocks spaces while typing in email fields.
  static final emailFormatters = <TextInputFormatter>[
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(254),
  ];

  static String? email(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Enter your email';
    if (s.contains('..') || !_email.hasMatch(s)) {
      return 'Enter a valid email (e.g. name@example.com)';
    }
    return null;
  }

  /// Limits phone fields to digits, max 10.
  static final phoneFormatters = <TextInputFormatter>[
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(10),
  ];

  static String? phone(String? v) =>
      _phone.hasMatch(v?.trim() ?? '') ? null : 'Enter a 10-digit phone number';
}
