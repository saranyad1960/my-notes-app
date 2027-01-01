import 'package:flutter/material.dart';
import 'package:flutter_country_selector/flutter_country_selector.dart';
import 'auth_text_field.dart';

/// The open part of the country dropdown: a search box and the countries whose
/// name or dial code match [search].
class CountryList extends StatelessWidget {
  final String search;
  final IsoCode selected;
  final ValueChanged<String> onSearch;
  final ValueChanged<IsoCode> onPick;
  const CountryList({
    super.key,
    required this.search,
    required this.selected,
    required this.onSearch,
    required this.onPick,
  });

  /// Listed before the others.
  static const _first = IsoCode.IN;

  @override
  Widget build(BuildContext context) {
    final names =
        CountrySelectorLocalization.of(context) ??
        CountrySelectorLocalizationEn();
    final text = search.toLowerCase();
    final code = text.replaceFirst('+', '');
    final matches =
        [
              for (final iso in IsoCode.values)
                (
                  iso: iso,
                  name: names.countryName(iso),
                  code: names.countryDialCode(iso),
                ),
            ]
            .where(
              (country) =>
                  country.name.toLowerCase().contains(text) ||
                  (code.isNotEmpty && country.code.startsWith(code)),
            )
            .toList()
          ..sort(
            (a, b) => a.iso == _first
                ? -1
                : b.iso == _first
                ? 1
                : a.name.compareTo(b.name),
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: AuthTextField(
            label: 'Search country',
            icon: Icons.search,
            isSearch: true,
            // Room for the results above the keyboard.
            bottomSpace: 200,
            onChanged: onSearch,
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: matches.length,
            itemBuilder: (context, i) {
              final country = matches[i];
              return ListTile(
                selected: country.iso == selected,
                title: Text(country.name),
                trailing: Text('+${country.code}'),
                onTap: () => onPick(country.iso),
              );
            },
          ),
        ),
      ],
    );
  }
}
