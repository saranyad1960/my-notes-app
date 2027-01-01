import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_form_field/phone_form_field.dart';

/// One phone field's country dropdown: null while closed, otherwise the text
/// searched for.
class CountryDropdownNotifier extends Notifier<String?> {
  CountryDropdownNotifier(this.field);

  /// Each phone field has its own dropdown.
  final PhoneController field;

  Completer<IsoCode?>? _picking;

  @override
  String? build() => null;

  /// Opens the list and completes with the picked country, or closes it.
  Future<IsoCode?> toggle() {
    if (state != null) {
      close();
      return Future.value();
    }
    state = '';
    return (_picking = Completer<IsoCode?>()).future;
  }

  void search(String text) => state = text.trim();

  void close([IsoCode? picked]) {
    if (state == null) return;
    state = null;
    _picking?.complete(picked);
    _picking = null;
  }
}

final countryDropdownProvider = NotifierProvider.autoDispose
    .family<CountryDropdownNotifier, String?, PhoneController>(
      CountryDropdownNotifier.new,
    );
