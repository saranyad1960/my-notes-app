import 'package:flutter/material.dart';
import 'package:flutter_country_selector/flutter_country_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_form_field/phone_form_field.dart';
import '../providers/country_dropdown_provider.dart';
import 'country_list.dart';

/// A phone controller starting at India, the default country.
PhoneController indianPhoneController() => PhoneController(
  initialValue: const PhoneNumber(isoCode: IsoCode.IN, nsn: ''),
);

/// Has the package's country button open our dropdown instead of its own sheet.
class _DropdownNavigator extends CountrySelectorNavigator {
  _DropdownNavigator(this.open) : super(searchAutofocus: false);

  /// Completes with the picked country.
  final Future<IsoCode?> Function() open;

  @override
  Future<IsoCode?> show(BuildContext context) => open();
}

/// Mobile number with a country code dropdown in front. Send
/// `controller.value.international`, which includes the code.
class PhoneField extends ConsumerWidget {
  final PhoneController controller;
  const PhoneField({super.key, required this.controller});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = ref.watch(countryDropdownProvider(controller));
    final menu = ref.read(countryDropdownProvider(controller).notifier);
    final theme = Theme.of(context);
    final names =
        CountrySelectorLocalization.of(context) ??
        CountrySelectorLocalizationEn();

    Future<IsoCode?> open() {
      FocusScope.of(context).unfocus();
      final picked = menu.toggle();
      // Scrolls the newly opened list into view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 200),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
      return picked;
    }

    return TapRegion(
      onTapOutside: (_) => menu.close(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          PhoneFormField(
            controller: controller,
            // Once an error shows, it follows edits and country changes.
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            shouldLimitLengthByCountry: true,
            decoration: const InputDecoration(labelText: 'Phone number'),
            countrySelectorNavigator: _DropdownNavigator(open),
            countryButtonStyle: CountryButtonStyle(
              textStyle: theme.textTheme.bodyLarge,
              flagSize: 20,
            ),
            // The OTP goes by SMS, so it has to be a mobile number.
            validator: PhoneValidator.compose([
              PhoneValidator.required(
                context,
                errorText: 'Enter your phone number',
              ),
              // Names the country, as several share a code such as +1.
              (number) => number!.isValid(type: PhoneNumberType.mobile)
                  ? null
                  : 'Enter a valid ${names.countryName(number.isoCode)} '
                        'mobile number',
            ]),
          ),
          if (search != null)
            Material(
              color: theme.colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: CountryList(
                search: search,
                selected: controller.value.isoCode,
                onSearch: menu.search,
                onPick: menu.close,
              ),
            ),
        ],
      ),
    );
  }
}
