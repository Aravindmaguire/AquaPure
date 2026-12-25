import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Custom painted AquaPure crest + wordmark used across Splash, Auth, and Home.
class AquaPureLogo extends StatelessWidget {
  const AquaPureLogo({
    super.key,
    this.size = 56,
    this.showWordmark = true,
    this.lightText = false,
  });

  final double size;
  final bool showWordmark;
  final bool lightText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryTextColor = lightText
        ? Colors.white
        : theme.colorScheme.onSurface;
    final secondaryTextColor = lightText
        ? Colors.white.withValues(alpha: 0.78)
        : theme.textTheme.bodyMedium?.color ?? AppColors.lightTextSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.28),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.aquaBright, AppColors.deepBlue],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.aqua.withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              Icons.water_drop_rounded,
              color: Colors.white,
              size: size * 0.54,
            ),
          ),
        ),
        if (showWordmark) ...[
          SizedBox(width: size * 0.24),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: size * 0.42,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: primaryTextColor,
                  ),
                  children: const [
                    TextSpan(text: 'Aqua'),
                    TextSpan(
                      text: 'Pure',
                      style: TextStyle(color: AppColors.aqua),
                    ),
                  ],
                ),
              ),
              Text(
                'PURIFICATION SYSTEMS',
                style: TextStyle(
                  fontSize: (size * 0.16).clamp(9.0, 12.0),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: secondaryTextColor,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
