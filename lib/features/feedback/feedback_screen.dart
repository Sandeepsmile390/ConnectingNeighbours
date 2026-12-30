import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';

class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final _formKey = GlobalKey<FormState>();
  final _commentCtrl = TextEditingController();
  String _category = 'suggestion';
  int _rating = 5;
  bool _submitting = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _submitting) return;
    setState(() => _submitting = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.feedback,
        data: {
          'category': _category,
          'rating': _rating,
          'comment': _commentCtrl.text.trim(),
        },
      );
      _commentCtrl.clear();
      if (mounted) {
        showAppSnack(context, 'Thank you! Your feedback has been submitted.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('Feedback'),
            )
          : null,
      body: SingleChildScrollView(
        child: PageContainer(
          maxWidth: 640,
          child: AppCard(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Help us improve',
                      style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    'Report a bug, request a feature, or share your experience with Connecting Neighbors.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    value: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(
                          value: 'suggestion', child: Text('Suggestion')),
                      DropdownMenuItem(value: 'bug', child: Text('Bug report')),
                      DropdownMenuItem(
                          value: 'complaint', child: Text('Complaint')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (v) =>
                        setState(() => _category = v ?? 'suggestion'),
                  ),
                  const SizedBox(height: 18),
                  Text('Rating', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(5, (i) {
                      final star = i + 1;
                      return IconButton(
                        tooltip: '$star stars',
                        onPressed: () => setState(() => _rating = star),
                        icon: Icon(
                          star <= _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 30,
                          color: star <= _rating ? c.warning : c.mutedText,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _commentCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Comments',
                      hintText: 'Tell us what worked well or what we should fix...',
                    ),
                    validator: (v) => Validators.required(v, label: 'Comments'),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(_submitting ? 'Sending...' : 'Submit feedback'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

