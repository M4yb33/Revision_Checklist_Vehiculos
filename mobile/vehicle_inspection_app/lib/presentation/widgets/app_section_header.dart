import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';
import 'emapa_logo_badge.dart';
import 'logout_confirmation.dart';

/// Shared institutional top header for all primary tabs (`Inicio`, `Revisiones`,
/// `Perfil`) guaranteeing consistent height, EMAPA navy surface, and a unified
/// top-right logout button in the exact same position across every tab.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleKey,
    this.titleIcon,
    this.showCircularLogo = false,
    this.logoKey,
    this.onLogout,
  });

  final String title;
  final String? subtitle;
  final Key? subtitleKey;
  final IconData? titleIcon;
  final bool showCircularLogo;
  final Key? logoKey;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.headerDark,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 10, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (showCircularLogo) ...[
                    EmapaLogoBadge.circular(
                      key: logoKey,
                      size: subtitle != null ? 42 : 34,
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (titleIcon != null) ...[
                    Icon(titleIcon, size: 20, color: Colors.white),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: subtitle != null ? 19 : 18,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            height: 1.2,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            key: subtitleKey,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.headerSubtitle,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('home_header_logout_button'),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    tooltip: 'Cerrar sesión',
                    onPressed: onLogout ?? () => confirmAndLogout(context),
                    color: Colors.white,
                    icon: const Icon(LucideIcons.logOut, size: 20),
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
