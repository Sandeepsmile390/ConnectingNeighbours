import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.foreground,
    this.background,
    this.icon,
  });

  final String label;
  final Color? foreground;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = foreground ?? c.primary;
    final bg = background ?? c.primarySoft;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppSpacing.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

StatusBadge postCategoryBadge(BuildContext context, String category) {
  final c = context.colors;
  return switch (category) {
    'announcement' => StatusBadge(
        label: 'Announcement',
        foreground: c.info,
        background: c.infoSoft,
        icon: Icons.campaign_rounded,
      ),
    'helpNeeded' => StatusBadge(
        label: 'Help needed',
        foreground: c.warning,
        background: c.warningSoft,
        icon: Icons.volunteer_activism_rounded,
      ),
    'lostFound' => StatusBadge(
        label: 'Lost & Found',
        foreground: c.primary,
        background: c.primarySoft,
        icon: Icons.travel_explore_rounded,
      ),
    'recommendation' => StatusBadge(
        label: 'Recommendation',
        foreground: c.success,
        background: c.successSoft,
        icon: Icons.thumb_up_alt_rounded,
      ),
    'safety' => StatusBadge(
        label: 'Safety',
        foreground: c.danger,
        background: c.dangerSoft,
        icon: Icons.shield_rounded,
      ),
    _ => StatusBadge(
        label: 'General',
        foreground: c.secondaryText,
        background: c.surfaceMuted,
      ),
  };
}

StatusBadge alertSeverityBadge(BuildContext context, String severity) {
  final c = context.colors;
  return switch (severity) {
    'emergency' => StatusBadge(
        label: 'Emergency',
        foreground: c.danger,
        background: c.dangerSoft,
        icon: Icons.warning_rounded,
      ),
    'high' => StatusBadge(
        label: 'High',
        foreground: c.danger,
        background: c.dangerSoft,
        icon: Icons.priority_high_rounded,
      ),
    'medium' => StatusBadge(
        label: 'Medium',
        foreground: c.warning,
        background: c.warningSoft,
        icon: Icons.info_outline_rounded,
      ),
    _ => StatusBadge(
        label: 'Low',
        foreground: c.info,
        background: c.infoSoft,
      ),
  };
}

