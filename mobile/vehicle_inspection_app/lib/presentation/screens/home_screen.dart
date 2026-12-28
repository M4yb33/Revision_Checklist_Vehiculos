import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/sync/pending_sync_counter.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_connection_provider.dart';
import '../widgets/app_section_header.dart';
import '../widgets/logout_confirmation.dart';
import 'profile_screen.dart';

/// Institutional mobile dashboard shell with three bottom-navigation tabs
/// (`Inicio`, `Revisiones`, `Perfil`), a single shared [AppSectionHeader] with
/// global logout across all tabs, uniform Lucide iconography, and primary
/// `Nueva revisión` CTA.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const int _maxRecentInspections = 3;

  static const List<String> _weekdaysEs = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  static const List<String> _monthsEs = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  late final AnimationController _entranceController;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;

  int _selectedIndex = 0;
  int _pendingSyncCount = 0;
  int _draftInspectionsCount = 0;
  int _localInspectionsCount = 0;
  List<LocalInspectionSummary> _recentInspections = const [];
  bool _entranceStarted = false;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _contentOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.025),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.easeOutCubic,
      ),
    );
    _loadDashboardData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) {
      return;
    }
    _entranceStarted = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entranceController.value = 1.0;
    } else {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  String _formattedCurrentDate() {
    final now = widget.clock?.call() ?? DateTime.now();
    final weekday = _weekdaysEs[now.weekday - 1];
    final month = _monthsEs[now.month - 1];
    return '$weekday, ${now.day} de $month de ${now.year}';
  }

  Future<void> _loadDashboardData() async {
    final counter = context.read<PendingSyncCounter>();
    final syncProvider = context.read<SyncConnectionProvider>();
    final pending = await counter.countPending();
    final drafts = await counter.countDraftInspections();
    final inspectionsCount = await counter.countLocalInspections();
    final recent = await counter.loadRecentInspections(
      limit: _maxRecentInspections,
    );
    await syncProvider.refreshPendingOnly();
    if (!mounted) {
      return;
    }
    setState(() {
      _pendingSyncCount = pending;
      _draftInspectionsCount = drafts;
      _localInspectionsCount = inspectionsCount;
      _recentInspections = recent;
    });
  }

  void _guardAccess(AuthProvider authProvider) {
    if (_redirectScheduled) {
      return;
    }

    String? targetRoute;
    if (authProvider.requiresPasswordChange) {
      targetRoute = AppRoutes.changePassword;
    } else if (!authProvider.isAuthenticated) {
      targetRoute = AppRoutes.login;
    }

    if (targetRoute == null) {
      return;
    }

    _redirectScheduled = true;
    final route = targetRoute;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
    });
  }

  Future<void> _openRoute(String route) async {
    await Navigator.of(context).pushNamed(route);
    if (mounted) {
      _loadDashboardData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    _guardAccess(authProvider);

    final profile = authProvider.profile;
    if (authProvider.requiresPasswordChange ||
        !authProvider.isAuthenticated ||
        profile == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final greetingName = profile.firstName.trim();

    final Widget header = switch (_selectedIndex) {
      0 => AppSectionHeader(
          title: 'Hola, $greetingName',
          subtitle: _formattedCurrentDate(),
          subtitleKey: const Key('home_current_date'),
          showCircularLogo: true,
          logoKey: const Key('home_header_logo'),
          onLogout: () => confirmAndLogout(context),
        ),
      1 => AppSectionHeader(
          title: 'Revisiones',
          titleIcon: LucideIcons.clipboardList,
          showCircularLogo: true,
          onLogout: () => confirmAndLogout(context),
        ),
      _ => AppSectionHeader(
          title: 'Perfil',
          titleIcon: LucideIcons.user,
          showCircularLogo: false,
          onLogout: () => confirmAndLogout(context),
        ),
    };

    final Widget activeTab = switch (_selectedIndex) {
      0 => KeyedSubtree(
          key: const ValueKey<int>(0),
          child: FadeTransition(
            opacity: _contentOpacity,
            child: SlideTransition(
              position: _contentSlide,
              child: _DashboardTab(
                pendingSyncCount: _pendingSyncCount,
                draftInspectionsCount: _draftInspectionsCount,
                recentInspections: _recentInspections,
                reduceMotion: reduceMotion,
                onCreateInspection: () =>
                    _openRoute(AppRoutes.createInspection),
                onOpenSync: () => _openRoute(AppRoutes.sync),
                onOpenInspectionsTab: () => setState(() => _selectedIndex = 1),
                onOpenMyInspections: () => _openRoute(AppRoutes.myInspections),
              ),
            ),
          ),
        ),
      1 => KeyedSubtree(
          key: const ValueKey<int>(1),
          child: _InspectionsTab(
            localInspectionsCount: _localInspectionsCount,
            onOpenMyInspections: () => _openRoute(AppRoutes.myInspections),
            onOpenChecklist: () => _openRoute(AppRoutes.checklist),
            onOpenIncidents: () => _openRoute(AppRoutes.incidents),
            onOpenHistory: () => _openRoute(AppRoutes.history),
          ),
        ),
      _ => const KeyedSubtree(
          key: ValueKey<int>(2),
          child: ProfileContent(),
        ),
    };

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: Column(
          children: [
            header,
            Expanded(
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) {
                  if (reduceMotion) {
                    return child;
                  }
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.015),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: activeTab,
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: NavigationBar(
            key: const Key('home_bottom_nav'),
            selectedIndex: _selectedIndex,
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.waterAccent.withValues(alpha: 0.14),
            surfaceTintColor: Colors.transparent,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(
                  LucideIcons.house,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
                selectedIcon: Icon(
                  LucideIcons.house,
                  size: 22,
                  color: AppColors.primaryDeep,
                ),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(
                  LucideIcons.clipboardList,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
                selectedIcon: Icon(
                  LucideIcons.clipboardList,
                  size: 22,
                  color: AppColors.primaryDeep,
                ),
                label: 'Revisiones',
              ),
              NavigationDestination(
                icon: Icon(
                  LucideIcons.user,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
                selectedIcon: Icon(
                  LucideIcons.user,
                  size: 22,
                  color: AppColors.primaryDeep,
                ),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.pendingSyncCount,
    required this.draftInspectionsCount,
    required this.recentInspections,
    required this.reduceMotion,
    required this.onCreateInspection,
    required this.onOpenSync,
    required this.onOpenInspectionsTab,
    required this.onOpenMyInspections,
  });

  final int pendingSyncCount;
  final int draftInspectionsCount;
  final List<LocalInspectionSummary> recentInspections;
  final bool reduceMotion;
  final VoidCallback onCreateInspection;
  final VoidCallback onOpenSync;
  final VoidCallback onOpenInspectionsTab;
  final VoidCallback onOpenMyInspections;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Focal primary action: purposeful hierarchy & Fitts's Law proportions
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Control semanal de vehículos',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Abre una nueva hoja semanal para registrar el estado de la unidad.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        key: const Key('home_create_inspection_button'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(192, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        onPressed: onCreateInspection,
                        icon: const Icon(LucideIcons.clipboardPlus, size: 20),
                        label: const Text('Nueva revisión'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                key: const Key('home_summary_strip'),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _SummaryMetricCell(
                          key: const Key('home_draft_metric'),
                          icon: LucideIcons.clipboardClock,
                          count: draftInspectionsCount,
                          label: 'En curso',
                          onTap: onOpenInspectionsTab,
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.border,
                      ),
                      Expanded(
                        child: _SummaryMetricCell(
                          key: const Key('home_pending_metric'),
                          icon: LucideIcons.refreshCw,
                          count: pendingSyncCount,
                          label: 'Pendientes de envío',
                          onTap: onOpenSync,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Icon(
                    LucideIcons.clipboardList,
                    size: 20,
                    color: AppColors.primaryDeep,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Revisiones recientes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('home_view_all_inspections_button'),
                    onPressed: onOpenInspectionsTab,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.secondaryBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Ver todas'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                child: recentInspections.isEmpty
                    ? Container(
                        key: const Key('home_empty_inspections_state'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 24,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              LucideIcons.clipboardList,
                              size: 24,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Sin revisiones registradas',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Usa «Nueva revisión» para iniciar una hoja semanal.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        key: const Key('home_recent_inspections_list'),
                        children: [
                          const Divider(),
                          for (var i = 0; i < recentInspections.length; i++) ...[
                            _RecentInspectionRow(
                              item: recentInspections[i],
                              onTap: onOpenMyInspections,
                            ),
                            if (i < recentInspections.length - 1)
                              const Divider(indent: 34)
                            else
                              const Divider(),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricCell extends StatelessWidget {
  const _SummaryMetricCell({
    super.key,
    required this.icon,
    required this.count,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final int count;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primaryDeep),
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentInspectionRow extends StatelessWidget {
  const _RecentInspectionRow({
    required this.item,
    required this.onTap,
  });

  final LocalInspectionSummary item;
  final VoidCallback onTap;

  String _statusLabel(String status) {
    return switch (status.toUpperCase()) {
      'DRAFT' => 'En curso',
      'COMPLETED' => 'Finalizada',
      'NOT_PERFORMED' => 'No realizada',
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context) {
    final title = (item.licensePlate != null &&
            item.licensePlate!.trim().isNotEmpty)
        ? item.licensePlate!.trim()
        : 'Revisión semanal';

    return InkWell(
      splashColor: AppColors.waterAccent.withValues(alpha: 0.10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
        child: Row(
          children: [
            const Icon(
              LucideIcons.truck,
              color: AppColors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Semana del ${item.weekStartDate}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                _statusLabel(item.status),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleActionRow extends StatelessWidget {
  const _ModuleActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      splashColor: AppColors.waterAccent.withValues(alpha: 0.10),
      leading: Icon(icon, size: 20, color: AppColors.primaryDeep),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
        ),
      ),
      trailing: const Icon(
        LucideIcons.chevronRight,
        size: 18,
        color: AppColors.textSecondary,
      ),
      onTap: onTap,
    );
  }
}

class _InspectionsTab extends StatelessWidget {
  const _InspectionsTab({
    required this.localInspectionsCount,
    required this.onOpenMyInspections,
    required this.onOpenChecklist,
    required this.onOpenIncidents,
    required this.onOpenHistory,
  });

  final int localInspectionsCount;
  final VoidCallback onOpenMyInspections;
  final VoidCallback onOpenChecklist;
  final VoidCallback onOpenIncidents;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: [
            Text(
              localInspectionsCount == 0
                  ? 'Aún no hay revisiones guardadas localmente en este dispositivo.'
                  : 'Tienes $localInspectionsCount ${localInspectionsCount == 1 ? 'revisión almacenada' : 'revisiones almacenadas'} en este dispositivo.',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            _ModuleActionRow(
              icon: LucideIcons.clipboardList,
              title: 'Mis revisiones',
              subtitle: 'Consultar hojas semanales activas y cerradas',
              onTap: onOpenMyInspections,
            ),
            const Divider(indent: 52),
            _ModuleActionRow(
              icon: LucideIcons.clipboardCheck,
              title: 'Checklist',
              subtitle: 'Completar la revisión diaria del vehículo',
              onTap: onOpenChecklist,
            ),
            const Divider(indent: 52),
            _ModuleActionRow(
              icon: LucideIcons.triangleAlert,
              title: 'Novedades',
              subtitle: 'Consultar y registrar novedades de la unidad',
              onTap: onOpenIncidents,
            ),
            const Divider(indent: 52),
            _ModuleActionRow(
              icon: LucideIcons.history,
              title: 'Historial',
              subtitle: 'Revisar versiones y cambios registrados',
              onTap: onOpenHistory,
            ),
            const Divider(),
          ],
        ),
      ),
    );
  }
}
