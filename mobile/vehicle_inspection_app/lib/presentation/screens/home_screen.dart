import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/sync/pending_sync_counter.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_connection_provider.dart';
import '../widgets/emapa_logo_badge.dart';
import 'profile_screen.dart';

/// Institutional mobile dashboard shell with three internal bottom-navigation
/// destinations (`Inicio`, `Revisiones`, `Perfil`) and an elevated `+` action
/// to start a new weekly vehicle inspection.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const int _maxRecentInspections = 3;

  late final AnimationController _entranceController;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;

  int _selectedIndex = 0;
  int _pendingSyncCount = 0;
  int _localInspectionsCount = 0;
  List<LocalInspectionSummary> _recentInspections = const [];
  bool _entranceStarted = false;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _contentOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.03),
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

  Future<void> _loadDashboardData() async {
    final counter = context.read<PendingSyncCounter>();
    final syncProvider = context.read<SyncConnectionProvider>();
    final pending = await counter.countPending();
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
    } else if (authProvider.status == AuthStatus.unauthenticated) {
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
      Navigator.of(context).pushReplacementNamed(route);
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

    if (authProvider.requiresPasswordChange ||
        authProvider.status == AuthStatus.unauthenticated) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final profile = authProvider.profile;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final greetingName =
        profile != null && profile.firstName.trim().isNotEmpty
            ? profile.firstName.trim()
            : 'Revisor';

    final Widget activeTab = switch (_selectedIndex) {
      0 => KeyedSubtree(
          key: const ValueKey<int>(0),
          child: FadeTransition(
            opacity: _contentOpacity,
            child: SlideTransition(
              position: _contentSlide,
              child: _DashboardTab(
                greetingName: greetingName,
                pendingSyncCount: _pendingSyncCount,
                recentInspections: _recentInspections,
                reduceMotion: reduceMotion,
                onLogout: () => confirmAndLogout(context),
                onOpenSync: () => _openRoute(AppRoutes.sync),
                onOpenInspectionsTab: () => setState(() => _selectedIndex = 1),
                onOpenMyInspections: () => _openRoute(AppRoutes.myInspections),
                onOpenChecklist: () => _openRoute(AppRoutes.checklist),
                onOpenIncidents: () => _openRoute(AppRoutes.incidents),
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
          child: SafeArea(
            top: false,
            child: ProfileContent(),
          ),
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
        appBar: _selectedIndex == 0
            ? null
            : AppBar(
                title: Text(
                  _selectedIndex == 1 ? 'Revisiones' : 'Perfil del revisor',
                ),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                    tooltip: 'Cerrar sesión',
                    onPressed: () => confirmAndLogout(context),
                    icon: const Icon(Icons.logout),
                  ),
                ],
              ),
        body: AnimatedSwitcher(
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
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: _selectedIndex == 2
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FloatingActionButton(
                  key: const Key('home_create_inspection_fab'),
                  tooltip: 'Nueva revisión',
                  backgroundColor: AppColors.primaryDeep,
                  foregroundColor: Colors.white,
                  elevation: 3,
                  onPressed: () => _openRoute(AppRoutes.createInspection),
                  child: const Icon(Icons.add),
                ),
              ),
        bottomNavigationBar: NavigationBar(
          key: const Key('home_bottom_nav'),
          selectedIndex: _selectedIndex,
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.waterAccent.withValues(alpha: 0.18),
          surfaceTintColor: Colors.transparent,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: AppColors.primaryDeep),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon:
                  Icon(Icons.assignment, color: AppColors.primaryDeep),
              label: 'Revisiones',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.primaryDeep),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.greetingName,
    required this.pendingSyncCount,
    required this.recentInspections,
    required this.reduceMotion,
    required this.onLogout,
    required this.onOpenSync,
    required this.onOpenInspectionsTab,
    required this.onOpenMyInspections,
    required this.onOpenChecklist,
    required this.onOpenIncidents,
  });

  final String greetingName;
  final int pendingSyncCount;
  final List<LocalInspectionSummary> recentInspections;
  final bool reduceMotion;
  final VoidCallback onLogout;
  final VoidCallback onOpenSync;
  final VoidCallback onOpenInspectionsTab;
  final VoidCallback onOpenMyInspections;
  final VoidCallback onOpenChecklist;
  final VoidCallback onOpenIncidents;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            color: AppColors.headerDark,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const EmapaLogoBadge(
                        key: Key('home_header_logo'),
                        height: 36,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hola, $greetingName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Gestión de revisiones vehiculares',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('home_header_logout_button'),
                        tooltip: 'Cerrar sesión',
                        onPressed: onLogout,
                        color: Colors.white,
                        icon: const Icon(Icons.logout),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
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
                          child: const Text('Ver todas'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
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
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.assignment_outlined,
                                    size: 30,
                                    color: AppColors.secondaryBlue,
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
                                    'Pulsa el botón + para iniciar una nueva hoja semanal.',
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
                                for (var i = 0;
                                    i < recentInspections.length;
                                    i++) ...[
                                  _RecentInspectionRow(
                                    item: recentInspections[i],
                                    onTap: onOpenMyInspections,
                                  ),
                                  if (i < recentInspections.length - 1)
                                    const Divider(indent: 52)
                                  else
                                    const Divider(),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Accesos rápidos',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Divider(),
                    _QuickActionRow(
                      icon: Icons.fact_check_outlined,
                      title: 'Checklist del día',
                      subtitle: 'Registrar resultados diarios de inspección',
                      onTap: onOpenChecklist,
                    ),
                    const Divider(indent: 52),
                    _QuickActionRow(
                      icon: Icons.report_problem_outlined,
                      title: 'Novedades',
                      subtitle: 'Registrar o consultar novedades del vehículo',
                      onTap: onOpenIncidents,
                    ),
                    const Divider(indent: 52),
                    _QuickActionRow(
                      icon: Icons.sync,
                      title: 'Sincronización',
                      subtitle: pendingSyncCount == 0
                          ? 'Consultar estado de catálogos y envíos'
                          : '$pendingSyncCount ${pendingSyncCount == 1 ? 'operación pendiente' : 'operaciones pendientes'} de envío',
                      onTap: onOpenSync,
                    ),
                    const Divider(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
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
      'DRAFT' => 'Borrador',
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
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
            const Icon(
              Icons.directions_car_outlined,
              color: AppColors.secondaryBlue,
              size: 22,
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
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                _statusLabel(item.status),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionRow extends StatelessWidget {
  const _QuickActionRow({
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      splashColor: AppColors.waterAccent.withValues(alpha: 0.10),
      leading: Icon(icon, color: AppColors.secondaryBlue),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimary,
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
        Icons.chevron_right,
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
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
            children: [
              Text(
                localInspectionsCount == 0
                    ? 'Aún no hay revisiones guardadas localmente. Pulsa + para crear una nueva hoja semanal.'
                    : 'Tienes $localInspectionsCount ${localInspectionsCount == 1 ? 'revisión almacenada' : 'revisiones almacenadas'} en este dispositivo.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              _QuickActionRow(
                icon: Icons.assignment_outlined,
                title: 'Mis revisiones',
                subtitle: 'Consultar hojas semanales activas y cerradas',
                onTap: onOpenMyInspections,
              ),
              const Divider(indent: 52),
              _QuickActionRow(
                icon: Icons.fact_check_outlined,
                title: 'Checklist',
                subtitle: 'Completar la revisión diaria del vehículo',
                onTap: onOpenChecklist,
              ),
              const Divider(indent: 52),
              _QuickActionRow(
                icon: Icons.report_problem_outlined,
                title: 'Novedades',
                subtitle: 'Consultar y registrar novedades de la unidad',
                onTap: onOpenIncidents,
              ),
              const Divider(indent: 52),
              _QuickActionRow(
                icon: Icons.history,
                title: 'Historial',
                subtitle: 'Revisar versiones y cambios registrados',
                onTap: onOpenHistory,
              ),
              const Divider(),
            ],
          ),
        ),
      ),
    );
  }
}
