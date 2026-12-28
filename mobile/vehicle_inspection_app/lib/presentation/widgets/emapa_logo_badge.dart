import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// Displays the official EMAPA institutional emblem (`Emapa.png`) or horizontal
/// banner (`BannerEmapa.png`) inside a crisp light surface with fixed dimensions
/// and a clean typographic fallback.
class EmapaLogoBadge extends StatelessWidget {
  const EmapaLogoBadge({
    super.key,
    this.height = 68,
    this.horizontal = false,
  });

  static const String heroTag = 'emapa_logo_hero';
  static const String emblemAssetPath = 'assets/images/Emapa.png';
  static const String bannerAssetPath = 'assets/images/BannerEmapa.png';

  final double height;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final assetPath = horizontal ? bannerAssetPath : emblemAssetPath;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: horizontal ? 12 : 16,
        vertical: horizontal ? 6 : 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Image.asset(
        assetPath,
        height: height,
        fit: BoxFit.contain,
        semanticLabel: horizontal
            ? 'Banner institucional de EMAPA'
            : 'Logotipo institucional de EMAPA',
        errorBuilder: (_, _, _) => Text(
          'EMAPA EP',
          style: TextStyle(
            color: AppColors.primaryDeep,
            fontSize: horizontal ? 16 : 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }
}
