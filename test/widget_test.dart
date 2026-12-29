import 'package:connecting_neighbors/core/theme/app_theme.dart';
import 'package:connecting_neighbors/shared/widgets/app_card.dart';
import 'package:connecting_neighbors/shared/widgets/state_views.dart';
import 'package:connecting_neighbors/shared/widgets/status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppCard, StatusBadge and EmptyState render in light & dark themes',
      (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  AppCard(
                    child: Column(
                      children: [
                        const Text('Connecting Neighbors'),
                        const SizedBox(height: 8),
                        postCategoryBadge(context, 'announcement'),
                      ],
                    ),
                  ),
                  const Expanded(
                    child: EmptyStateView(
                      icon: Icons.forum_outlined,
                      title: 'Quiet day',
                      message: 'Share an update',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Connecting Neighbors'), findsOneWidget);
      expect(find.text('Announcement'), findsOneWidget);
      expect(find.text('Quiet day'), findsOneWidget);
    }
  });
}
