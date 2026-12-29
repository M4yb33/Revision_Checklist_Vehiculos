import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// Displays the official EMAPA institutional emblem (`Emapa.png`), horizontal
/// banner (`BannerEmapa.png`), or compact circular logo (`EmapaLogo.jpeg`).
class EmapaLogoBadge extends StatelessWidget {
  const EmapaLogoBadge({
    super.key,
    this.height = 68,
    this.horizontal = false,
  })  : circular = false,
        size = height;

  /// Compact circular EMAPA logo (`EmapaLogo.jpeg`) for Home and internal headers.
  const EmapaLogoBadge.circular({
    super.key,
    this.size = 40,
  })  : circular = true,
        height = size,
        horizontal = false;

  static const String heroTag = 'emapa_logo_hero';
  static const String emblemAssetPath = 'assets/images/Emapa.png';
  static const String bannerAssetPath = 'assets/images/BannerEmapa.png';
  static const String circularAssetPath = 'assets/images/EmapaLogo.jpeg';

  final double height;
  final double size;
  final bool horizontal;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    if (circular) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.25),
            width: 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          circularAssetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'Logotipo circular institucional de EMAPA',
          errorBuilder: (_, _, _) => Center(
            child: Text(
              'EP',
              style: TextStyle(
                color: AppColors.primaryDeep,
                fontSize: size * 0.34,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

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
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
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
