import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 40,
    this.showVerified = false,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final bool showVerified;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.primarySoft,
        border: Border.all(color: c.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.network(
              imageUrl!,
              fit: BoxFit.cover,
              width: size,
              height: size,
              cacheWidth: (size * 3).round(),
              errorBuilder: (_, __, ___) => _Initials(
                initials: initialsOf(name),
                size: size,
                color: c.primary,
              ),
            )
          : _Initials(
              initials: initialsOf(name),
              size: size,
              color: c.primary,
            ),
    );

    if (!showVerified) return avatar;

    final badgeSize = (size * 0.36).clamp(14.0, 20.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: c.success,
                shape: BoxShape.circle,
                border: Border.all(color: c.surface, width: 1.5),
              ),
              child: Icon(
                Icons.check_rounded,
                size: badgeSize * 0.65,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({
    required this.initials,
    required this.size,
    required this.color,
  });

  final String initials;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

class VerifiedInlineBadge extends StatelessWidget {
  const VerifiedInlineBadge({super.key, this.size = 15});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Verified resident',
      child: Icon(
        Icons.verified_rounded,
        size: size,
        color: context.colors.success,
      ),
    );
  }
}

