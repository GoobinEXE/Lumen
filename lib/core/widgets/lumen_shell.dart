import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/calendar/presentation/routine_calendar_screen.dart';
import '../../features/home/presentation/home_ficha_screen.dart';
import '../../features/medications/presentation/medications_screen.dart';
import '../../features/medications/presentation/providers/medication_providers.dart';
import '../../features/medications/service/medication_notification_bus.dart';
import '../../features/onboarding/presentation/first_launch_onboarding.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/routine_mood/presentation/daily_routine_screen.dart';
import '../../features/tasks/presentation/task_providers.dart';
import '../../features/tasks/service/task_notification_bus.dart';
import '../../features/tasks/presentation/tasks_hub_screen.dart';
import '../../features/therapist_export/presentation/clinical_folder_screen.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../icons/app_icons.dart';
import '../notifications/local_notifications_host.dart';
import '../localization/locale_provider.dart';
import '../theme/lumen_glass_style.dart';
import 'glass_nav_bar.dart';

const _homeRoute = '/';
const _routineRoute = '/routine';
const _medsRoute = '/meds';
const _clinicalFolderRoute = '/clinical-folder';

enum _ShellTab { home, routine, meds, clinicFolder }

// Atalhos e notificações abrem a aba de destino na raiz e não mexem na
// pilha da aba de origem. Só a tab bar preserva as pilhas.
void openRoutineScreen(BuildContext context) {
  _LumenShellScope.of(context).openTab(_ShellTab.routine);
}

void openMedicationsScreen(BuildContext context) {
  _LumenShellScope.of(context).openTab(_ShellTab.meds);
}

void openClinicalFolderScreen(BuildContext context) {
  _LumenShellScope.of(context).openTab(_ShellTab.clinicFolder);
}

/// Empilha [builder] na pilha dona [tab], nunca na aba de quem chamou.
/// A pilha volta à raiz antes do push, então toques repetidos deixam uma
/// tela só.
void _pushOnTab(
  _LumenShellScope scope,
  _ShellTab tab,
  WidgetBuilder builder,
) {
  scope.openTab(tab);
  void push(int retriesLeft) {
    final nav = scope.navigatorFor(tab);
    if (nav == null) {
      // Aba nunca visitada: o Navigator monta no próximo frame.
      if (retriesLeft > 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => push(retriesLeft - 1),
        );
      }
      return;
    }
    nav.popUntil((route) => route.isFirst);
    nav.push(MaterialPageRoute<void>(builder: builder));
  }

  push(3);
}

/// Central de Tarefas: pilha do Dia, por cima do checklist de hoje.
void openTasksHub(BuildContext context) {
  _pushOnTab(
    _LumenShellScope.of(context),
    _ShellTab.routine,
    (_) => const TasksHubScreen(),
  );
}

/// Meus dias: pilha do Início.
void openRoutineCalendarScreen(BuildContext context) {
  _pushOnTab(
    _LumenShellScope.of(context),
    _ShellTab.home,
    (_) => const RoutineCalendarScreen(),
  );
}

/// Perfil e ajustes: pilha do Início. Sem shell (testes), empilha no
/// [Navigator] do próprio contexto.
void openProfileScreen(BuildContext context) {
  final scope = context.getInheritedWidgetOfExactType<_LumenShellScope>();
  if (scope == null) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
    return;
  }
  _pushOnTab(scope, _ShellTab.home, (_) => const ProfileScreen());
}

class _LumenShellScope extends InheritedWidget {
  const _LumenShellScope({
    required this.openTab,
    required this.navigatorFor,
    required this.activeTab,
    required super.child,
  });

  final ValueChanged<_ShellTab> openTab;
  final NavigatorState? Function(_ShellTab tab) navigatorFor;
  final _ShellTab Function() activeTab;

  static _LumenShellScope of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_LumenShellScope>();
    assert(scope != null, 'LumenShell scope missing');
    return scope!;
  }

  @override
  bool updateShouldNotify(_LumenShellScope oldWidget) =>
      openTab != oldWidget.openTab ||
      navigatorFor != oldWidget.navigatorFor ||
      activeTab != oldWidget.activeTab;
}

class LumenShell extends ConsumerStatefulWidget {
  const LumenShell({super.key});

  @override
  ConsumerState<LumenShell> createState() => _LumenShellState();
}

class _LumenShellState extends ConsumerState<LumenShell>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  final List<GlobalKey<NavigatorState>> _navKeys =
      List<GlobalKey<NavigatorState>>.generate(
        _ShellTab.values.length,
        (_) => GlobalKey<NavigatorState>(),
      );
  late final List<_StackObserver> _observers;
  final List<int> _tabHistory = <int>[_ShellTab.home.index];
  final ValueNotifier<bool> _activeCanPopNotifier = ValueNotifier<bool>(false);
  int _index = _ShellTab.home.index;
  bool _nestedPopInProgress = false;
  bool _stackRefreshQueued = false;
  /// Destino da animação do PageView em curso; as páginas do meio do
  /// caminho não viram aba ativa.
  int? _animatingTo;
  late final VoidCallback _onOpenMedications;
  late final VoidCallback _onOpenRoutine;
  int _seenOpens = 0;
  int _seenRoutineOpens = 0;
  DateTime? _lastMedsNavigation;
  DateTime? _lastRoutineNavigation;

  @override
  void initState() {
    super.initState();
    _observers = List<_StackObserver>.generate(
      _ShellTab.values.length,
      (_) => _StackObserver(_onStackChanged),
    );
    WidgetsBinding.instance.addObserver(this);
    _seenOpens = MedicationNotificationBus.openMedications.value;
    _onOpenMedications = () {
      final next = MedicationNotificationBus.openMedications.value;
      if (next == _seenOpens) return;
      _seenOpens = next;
      _openMedicationsFromAlarm();
    };
    MedicationNotificationBus.openMedications.addListener(_onOpenMedications);
    if (_seenOpens > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openMedicationsFromAlarm();
      });
    }
    _seenRoutineOpens = TaskNotificationBus.openRoutine.value;
    _onOpenRoutine = () {
      final next = TaskNotificationBus.openRoutine.value;
      if (next == _seenRoutineOpens) return;
      _seenRoutineOpens = next;
      _openRoutineFromAlarm();
    };
    TaskNotificationBus.openRoutine.addListener(_onOpenRoutine);
    if (_seenRoutineOpens > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRoutineFromAlarm();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FirstLaunchOnboarding.maybeShow(context, ref);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    MedicationNotificationBus.openMedications.removeListener(
      _onOpenMedications,
    );
    TaskNotificationBus.openRoutine.removeListener(_onOpenRoutine);
    _pageController.dispose();
    _activeCanPopNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Toques no alarme do sistema avisam os buses, que recarregam as telas.
    LocalNotificationsHost.consumeSystemAlarmTaps(notifyUi: true);
    ref.invalidate(medicationsListProvider);
    ref.read(todayMedicationLogsProvider.notifier).loadTodayLogs();
    // Na virada do dia, água, Foco e cards de hoje passam a ser os do novo dia.
    ref.invalidate(todayDayStateProvider);
    ref.invalidate(todaySnapshotsProvider);
    ref.read(tasksListProvider.notifier).load();
  }

  void _onStackChanged() {
    if (!mounted || _stackRefreshQueued) return;
    _stackRefreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _stackRefreshQueued = false;
      if (mounted) _syncActiveCanPop();
    });
  }

  void _syncActiveCanPop() {
    final canPop = _navKeys[_index].currentState?.canPop() ?? false;
    if (_activeCanPopNotifier.value != canPop) {
      _activeCanPopNotifier.value = canPop;
    }
  }

  void _remember(int index) {
    if (_tabHistory.last == index) return;
    _tabHistory.remove(index);
    _tabHistory.add(index);
  }

  /// Toque na tab bar: cada aba guarda onde parou. Tocar na aba ativa volta
  /// à raiz dela.
  void _onNavSelected(int index) {
    if (!mounted) return;
    if (index == _index) {
      _popToRoot(index);
      return;
    }
    _switchTo(index);
  }

  /// Atalho ou notificação: a aba de destino abre na raiz; a de origem fica
  /// como estava.
  void _openTab(_ShellTab tab) {
    if (!mounted) return;
    final index = tab.index;
    _popToRoot(index);
    if (index == _index) {
      _syncActiveCanPop();
      return;
    }
    _switchTo(index);
  }

  void _switchTo(int index) {
    _remember(index);
    if (!MediaQuery.disableAnimationsOf(context)) {
      HapticFeedback.selectionClick();
    }
    setState(() => _index = index);
    _moveTo(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncActiveCanPop();
    });
  }

  void _popToRoot(int index) {
    final navigator = _navKeys[index].currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  void _moveTo(int index) {
    if (!_pageController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _index == index) _moveTo(index);
      });
      return;
    }
    // Android: jump evita ~280 ms de animatedBuilder + glass a cada frame
    // na troca de aba (principal fonte de travamento relatada nos testes).
    final skipPageAnim = MediaQuery.disableAnimationsOf(context) ||
        (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
    if (skipPageAnim) {
      _animatingTo = null;
      _pageController.jumpToPage(index);
      return;
    }
    _animatingTo = index;
    _pageController
        .animateToPage(
          index,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (_animatingTo == index) _animatingTo = null;
        });
  }

  void _onPageChanged(int index) {
    // Animação de várias páginas passa pelas do meio; só o destino conta.
    final target = _animatingTo;
    if (target != null && index != target) return;
    _remember(index);
    if (!mounted || index == _index) return;
    setState(() => _index = index);
    _syncActiveCanPop();
  }

  void _popVisibleTab() {
    final navigator = _navKeys[_index].currentState;
    if (navigator == null || !navigator.canPop()) return;
    _nestedPopInProgress = true;
    navigator.pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _nestedPopInProgress = false;
    });
  }

  void _onSystemBack(bool didPop, Object? _) {
    if (didPop || _nestedPopInProgress) return;
    final navigator = _navKeys[_index].currentState;
    if (navigator != null && navigator.canPop()) return;
    if (_index == _ShellTab.home.index) return;
    _selectPreviousTab();
  }

  void _selectPreviousTab() {
    if (_tabHistory.length > 1 && _tabHistory.last == _index) {
      _tabHistory.removeLast();
    }
    final previous = _tabHistory.isEmpty
        ? _ShellTab.home.index
        : _tabHistory.last;
    if (previous == _index) return;
    setState(() => _index = previous);
    _moveTo(previous);
    _syncActiveCanPop();
  }

  void _openMedicationsFromAlarm() {
    if (!mounted) return;
    final now = DateTime.now();
    final last = _lastMedsNavigation;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      return;
    }
    _lastMedsNavigation = now;
    _openTab(_ShellTab.meds);
  }

  void _openRoutineFromAlarm() {
    if (!mounted) return;
    final now = DateTime.now();
    final last = _lastRoutineNavigation;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      return;
    }
    _lastRoutineNavigation = now;
    _openTab(_ShellTab.routine);
  }

  ScrollPhysics _pagePhysics(BuildContext context, {required bool canPop}) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion || canPop) {
      return const NeverScrollableScrollPhysics();
    }
    return const PageScrollPhysics();
  }

  List<GlassNavDestination> _destinations(AppLocalizations l10n) {
    return [
      GlassNavDestination(
        icon: AppIcons.home,
        selectedIcon: AppIcons.homeFilled,
        label: l10n.navHome,
        symbol: 'clock',
        selectedSymbol: 'clock.fill',
        hint: l10n.navOpensTabHint(l10n.navHome),
      ),
      GlassNavDestination(
        icon: AppIcons.routine,
        selectedIcon: AppIcons.routineFilled,
        label: l10n.navRoutine,
        symbol: 'sun.max',
        selectedSymbol: 'sun.max.fill',
        hint: l10n.navOpensTabHint(l10n.navRoutine),
      ),
      GlassNavDestination(
        icon: AppIcons.medication,
        selectedIcon: AppIcons.medicationFilled,
        label: l10n.navMeds,
        symbol: 'pills',
        selectedSymbol: 'pills.fill',
        hint: l10n.navOpensTabHint(l10n.navMeds),
      ),
      GlassNavDestination(
        icon: AppIcons.clinic,
        selectedIcon: AppIcons.clinicFilled,
        label: l10n.navClinicalFolder,
        symbol: 'heart.text.square',
        selectedSymbol: 'heart.text.square.fill',
        hint: l10n.navOpensTabHint(l10n.navClinicalFolder),
      ),
    ];
  }

  Widget _buildTabBar(AppLocalizations l10n) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pageController,
        builder: (context, _) {
          final page = _pageController.hasClients
              ? (_pageController.page ?? _index.toDouble())
              : _index.toDouble();
          return GlassNavBar(
            position: page,
            onSelected: _onNavSelected,
            destinations: _destinations(l10n),
          );
        },
      ),
    );
  }

  Widget _buildPageView(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _activeCanPopNotifier,
      builder: (context, activeCanPop, _) {
        final shellCanPop = _index == _ShellTab.home.index || activeCanPop;
        return PopScope<Object?>(
          canPop: shellCanPop,
          onPopInvokedWithResult: _onSystemBack,
          child: PageView(
            controller: _pageController,
            physics: _pagePhysics(context, canPop: activeCanPop),
            onPageChanged: _onPageChanged,
            children: [
              for (final tab in _ShellTab.values)
                _ShellPage(
                  key: ValueKey<String>(tab.name),
                  navigatorKey: _navKeys[tab.index],
                  observer: _observers[tab.index],
                  enabled: _index == tab.index,
                  routeName: _routeName(tab),
                  onPopNested: _popVisibleTab,
                  child: _rootFor(tab),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final media = MediaQuery.of(context);
    final materialChrome = lumenUsesMaterialChrome();
    // iOS: full-bleed atrás da cápsula; inset só em MediaQuery.padding.
    // Android: Scaffold.bottomNavigationBar empurra o body (sem overlap).
    // Teclado: resize false + viewInsets zerados no shell — tab bar não sobe.
    // Sheets (useRootNavigator) leem o MediaQuery da overlay com teclado.

    final shellMedia = media.copyWith(viewInsets: EdgeInsets.zero);

    return MediaQuery(
      data: shellMedia,
      child: _LumenShellScope(
        openTab: _openTab,
        navigatorFor: (tab) => _navKeys[tab.index].currentState,
        activeTab: () => _ShellTab.values[_index],
        child: materialChrome
            ? Scaffold(
                extendBody: false,
                resizeToAvoidBottomInset: false,
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                body: _buildPageView(context),
                bottomNavigationBar: _buildTabBar(l10n),
              )
            : Scaffold(
                extendBody: true,
                resizeToAvoidBottomInset: false,
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    MediaQuery(
                      data: shellMedia.copyWith(
                        padding: shellMedia.padding.copyWith(
                          bottom: GlassNavBar.reservedBottom(context),
                        ),
                      ),
                      child: _buildPageView(context),
                    ),
                    Positioned(
                      left: GlassNavBar.shellHorizontalInset(),
                      right: GlassNavBar.shellHorizontalInset(),
                      bottom: shellMedia.viewPadding.bottom +
                          GlassNavBar.shellBottomGap(),
                      child: _buildTabBar(l10n),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

String _routeName(_ShellTab tab) {
  return switch (tab) {
    _ShellTab.home => _homeRoute,
    _ShellTab.routine => _routineRoute,
    _ShellTab.meds => _medsRoute,
    _ShellTab.clinicFolder => _clinicalFolderRoute,
  };
}

Widget _rootFor(_ShellTab tab) {
  return switch (tab) {
    _ShellTab.home => const HomeFichaScreen(),
    _ShellTab.routine => const DailyRoutineScreen(),
    _ShellTab.meds => const MedicationsScreen(),
    _ShellTab.clinicFolder => const ClinicalFolderScreen(),
  };
}

class _ShellPage extends StatefulWidget {
  const _ShellPage({
    super.key,
    required this.navigatorKey,
    required this.observer,
    required this.enabled,
    required this.routeName,
    required this.onPopNested,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final NavigatorObserver observer;
  final bool enabled;
  final String routeName;
  final VoidCallback onPopNested;
  final Widget child;

  @override
  State<_ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<_ShellPage>
    with AutomaticKeepAliveClientMixin {
  /// Monta o Navigator só na primeira visita; depois mantém vivo.
  bool _visited = false;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _visited = true;
  }

  @override
  void didUpdateWidget(covariant _ShellPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_visited) {
      _visited = true;
      updateKeepAlive();
    }
  }

  @override
  bool get wantKeepAlive => _visited;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_visited) {
      return const SizedBox.shrink();
    }
    return NavigatorPopHandler<void>(
      enabled: widget.enabled,
      onPopWithResult: (_) {
        if (!widget.enabled) return;
        widget.onPopNested();
      },
      child: Navigator(
        key: widget.navigatorKey,
        observers: [widget.observer],
        onGenerateRoute: (_) {
          return MaterialPageRoute<void>(
            settings: RouteSettings(name: widget.routeName),
            builder: (_) => widget.child,
          );
        },
      ),
    );
  }
}

class _StackObserver extends NavigatorObserver {
  _StackObserver(this.onChanged);

  final VoidCallback onChanged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    onChanged();
  }
}

