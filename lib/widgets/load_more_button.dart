import 'package:flutter/material.dart';
import 'app_snackbar.dart';
import 'primary_button.dart';

/// Loads the next page of a list and reports any failure.
class LoadMoreButton extends StatelessWidget {
  final bool isLoading;

  /// Returns an error message, or null on success.
  final Future<String?> Function() onLoadMore;
  const LoadMoreButton({
    super.key,
    required this.isLoading,
    required this.onLoadMore,
  });

  @override
  Widget build(BuildContext context) => PrimaryButton(
    text: 'Load more',
    isLoading: isLoading,
    onPressed: () async {
      final error = await onLoadMore();
      if (error != null && context.mounted) AppSnackbar.error(context, error);
    },
  );
}
