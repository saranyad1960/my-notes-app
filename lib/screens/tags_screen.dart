import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/main_tab_provider.dart';
import '../providers/notes_feed.dart';
import '../providers/notes_provider.dart';
import '../services/notes_api.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_background.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/surface_card.dart';

/// Every tag with how many notes it is on, most used first.
class TagsScreen extends ConsumerWidget {
  const TagsScreen({super.key});

  /// Shows Home with only the notes that have [tag].
  void _showNotes(BuildContext context, WidgetRef ref, NoteTag tag) {
    ref
        .read(notesFilterProvider.notifier)
        .apply(tags: {tag}, sort: ref.read(notesFilterProvider).sort);
    ref.read(mainTabProvider.notifier).show(MainTabNotifier.home);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(tagCountsProvider, AppSnackbar.onLoadError(context));
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Tags')),
      body: AuthBackground(
        child: ref
            .watch(tagCountsProvider)
            .when(
              skipLoadingOnRefresh: false,
              loading: () => const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: Column(
                  spacing: 12,
                  children: [
                    ShimmerBox(width: double.infinity, height: 56),
                    ShimmerBox(width: double.infinity, height: 56),
                    ShimmerBox(width: double.infinity, height: 56),
                  ],
                ),
              ),
              error: (_, _) => Center(
                child: RetryButton(
                  label: 'Could not load tags. Tap to retry',
                  onPressed: () => ref.invalidate(tagCountsProvider),
                ),
              ),
              data: (counts) => counts.isEmpty
                  ? const Center(child: Text('No tags yet.'))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: SurfaceCard(
                        child: Column(
                          children: [
                            for (final (i, count) in counts.indexed) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                ),
                              _row(context, ref, count),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
      ),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, TagCount item) {
    final used = item.count > 0;
    return ListTile(
      enabled: used,
      title: Text(item.tag.name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(item.count == 1 ? '1 note' : '${item.count} notes'),
          // Kept in the layout so the counts stay lined up.
          Visibility.maintain(
            visible: used,
            child: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      onTap: () => _showNotes(context, ref, item.tag),
    );
  }
}
