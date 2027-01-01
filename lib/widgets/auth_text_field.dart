import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AuthTextField extends StatefulWidget {
  /// Floating label; leave null to use [hint] only.
  final String? label;
  final String? hint;
  final IconData? icon;
  final TextEditingController? controller;
  final bool isPassword;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? formatters;
  final int maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;

  /// Space kept clear below the field when it scrolls above the keyboard.
  final double bottomSpace;

  /// Draws a filled pill, as a search bar.
  final bool isSearch;

  const AuthTextField({
    super.key,
    this.label,
    this.hint,
    this.icon,
    this.controller,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.formatters,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.isSearch = false,
    this.bottomSpace = 20,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final searchBorder = widget.isSearch
        ? OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide.none,
          )
        : null;
    // The same focus ring as other fields, kept in the pill shape.
    final searchFocusedBorder = searchBorder?.copyWith(
      borderSide: Theme.of(
        context,
      ).inputDecorationTheme.focusedBorder?.borderSide,
    );
    return TextFormField(
      controller: widget.controller,
      obscureText: widget.isPassword && _obscure,
      keyboardType: widget.keyboardType,
      validator: widget.validator,
      inputFormatters: widget.formatters,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      onChanged: widget.onChanged,
      scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, widget.bottomSpace),
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        alignLabelWithHint: true,
        prefixIcon: widget.icon == null ? null : Icon(widget.icon),
        suffixIcon: widget.isPassword
            ? IconButton(
                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscure = !_obscure),
              )
            : null,
        filled: widget.isSearch ? true : null,
        fillColor: widget.isSearch
            ? Theme.of(context).colorScheme.surfaceContainer
            : null,
        enabledBorder: searchBorder,
        focusedBorder: searchFocusedBorder,
      ),
    );
  }
}
