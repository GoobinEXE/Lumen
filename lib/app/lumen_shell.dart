import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/app_update/presentation/app_update_providers.dart';
import '../features/calendar/presentation/routine_calendar_screen.dart';
import '../features/exit_checklist/presentation/exit_widget_providers.dart';
import '../features/energy_curve/presentation/energy_focus_screen.dart';
import '../features/home/presentation/home_ficha_screen.dart';
import '../features/medications/presentation/medications_screen.dart';
import '../features/medications/presentation/providers/medication_providers.dart';
import '../features/medications/service/medication_notification_bus.dart';
import '../features/bedtime/data/bedtime_prefs.dart';
import '../features/bedtime/data/sleep_signals_sync.dart';
import '../features/onboarding/presentation/first_launch_onboarding.dart';
import '../features/profile/data/user_profile_repository.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/routine_mood/presentation/daily_routine_screen.dart';
import '../features/sleep_analytics/presentation/patterns_screen.dart';
import '../features/tasks/presentation/task_providers.dart';
import '../features/tasks/service/task_notification_bus.dart';
import '../features/tasks/presentation/task_focus_screen.dart';
import '../features/tasks/presentation/tasks_hub_screen.dart';
import '../features/therapist_export/presentation/clinical_folder_screen.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../core/icons/app_icons.dart';
import '../core/notifications/local_notifications_host.dart';
import '../core/notifications/reminder_notification_bus.dart';
import '../core/providers.dart';
import '../core/time/civil_day.dart';
import '../core/time/lumen_day_store.dart';
import '../core/localization/locale_provider.dart';
import '../core/theme/lumen_glass_style.dart';
import '../core/widgets/glass_nav_bar.dart';
import 'passive_reminders.dart';
import 'shell_notification_router.dart';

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
void _pushOnTab(_LumenShellScope scope, _ShellTab tab, WidgetBuilder builder) {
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

/// Modo "Uma coisa só": navegador raiz, sem a barra de abas, para a tarefa
/// ficar sozinha na tela.
void openTaskFocus(BuildContext context, String taskId) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => TaskFocusScreen(taskId: taskId)),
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

/// Seus padrões: pilha do Início.
void openPatternsScreen(BuildContext context) {
  _pushOnTab(
    _LumenShellScope.of(context),
    _ShellTab.home,
    (_) => const PatternsScreen(),
  );
}

/// Energia e foco: abre na pilha do Início, a partir do card da curva.
void openEnergyFocusScreen(BuildContext context) {
  _pushOnTab(
    _LumenShellScope.of(context),
    _ShellTab.home,
    (_) => const EnergyFocusScreen(),
  );
}

/// Perfil: abre no navegador raiz, por cima das abas, sem a barra de
/// navegação; volta pelo botão ou pelo gesto.
void openProfileScreen(BuildContext context) {
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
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
  late final ShellNotificationRouter _notificationRouter;
  late final _MergedCounter _routineRequests;

  @override
  void initState() {
    super.initState();
    // A barra nativa mede a si própria; a reserva sob as abas acompanha.
    GlassNavBar.nativeExtent.addListener(_onNativeBarMeasured);
    _observers = List<_StackObserver>.generate(
      _ShellTab.values.length,
      (_) => _StackObserver(_onStackChanged),
    );
    WidgetsBinding.instance.addObserver(this);
    // Tarefa e lembrete de check-in abrem o Dia; consulta, a Pasta clínica.
    _routineRequests = _MergedCounter([
      TaskNotificationBus.openRoutine,
      ReminderNotificationBus.openCheckIn,
    ]);
    _notificationRouter = ShellNotificationRouter(
      medications: MedicationNotificationBus.openMedications,
      routine: _routineRequests,
      clinical: ReminderNotificationBus.openClinicalFolder,
      onOpenMedications: () => _openTab(_ShellTab.meds),
      onOpenRoutine: () => _openTab(_ShellTab.routine),
      onOpenClinical: () => _openTab(_ShellTab.clinicFolder),
    );
    final pending = _notificationRouter.start();
    if (pending.medications || pending.routine || pending.clinical) {
      // App aberto pelo toque na notificação: a aba abre depois do 1º frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (pending.medications) _notificationRouter.openMedications();
        if (pending.routine) _notificationRouter.openRoutine();
        if (pending.clinical) _notificationRouter.openClinical();
      });
    }
    // Toque na notificação de versão nova: abre a página de download.
    ReminderNotificationBus.appUpdatePage.addListener(_onAppUpdatePage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onAppUpdatePage();
      syncPassiveReminders(ref);
      // Remédio que segue a hora de dormir confere o horário na abertura.
      alignBedtimeMedications(ref);
      // Foco Sono, atalhos e detecção de sono que chegaram com o app fechado.
      ref.read(sleepSignalsPlatformProvider).onSignalsChanged(() {
        if (mounted) syncSleepSignals(ref);
      });
      syncSleepSignals(ref);
      // Toques no widget "Cadê minhas coisas?" com o app fechado.
      ref.read(exitWidgetSyncProvider).sync();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FirstLaunchOnboarding.maybeShow(context, ref);
    });
  }

  @override
  void dispose() {
    GlassNavBar.nativeExtent.removeListener(_onNativeBarMeasured);
    WidgetsBinding.instance.removeObserver(this);
    _notificationRouter.dispose();
    ReminderNotificationBus.appUpdatePage.removeListener(_onAppUpdatePage);
    _routineRequests.dispose();
    _pageController.dispose();
    _activeCanPopNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Toques no alarme do sistema avisam os buses, que recarregam as telas.
    LocalNotificationsHost.consumeSystemAlarmTaps(notifyUi: true);
    // O dia da pessoa vira quando ela dorme: recalcula antes das telas de
    // hoje. Sem a noite de hoje lida, pede o sono de novo ao app de saúde.
    ref.invalidate(lumenDayClockProvider);
    final lastSleep = readLastSleep(ref.read(sharedPreferencesProvider));
    if (lastSleep == null || !isSameCivilDay(lastSleep.wake, DateTime.now())) {
      ref.invalidate(sleepHistoryProvider);
    }
    ref.invalidate(medicationsListProvider);
    ref.read(todayMedicationLogsProvider.notifier).loadTodayLogs();
    // Na virada do dia, água, Foco e cards de hoje passam a ser os do novo dia.
    ref.invalidate(todayDayStateProvider);
    ref.invalidate(todaySnapshotsProvider);
    // Água e atenção plena que outros apps gravaram enquanto o Lumen dormia.
    ref.invalidate(externalDayIntakeProvider);
    ref.read(tasksListProvider.notifier).load();
    // APK do site: confere versão nova (no máximo uma busca por dia).
    ref.invalidate(appUpdateOfferProvider);
    // Consulta fixa e check-in aleatório planejam os próximos dias.
    syncPassiveReminders(ref);
    // Sinais de sono do sistema e acessos liberados em Ajustes.
    syncSleepSignals(ref);
    ref.invalidate(sleepSignalsStatusProvider);
    ref.read(exitWidgetSyncProvider).sync();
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

  void _onNativeBarMeasured() {
    if (mounted) setState(() {});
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
  void _onAppUpdatePage() {
    final url = ReminderNotificationBus.appUpdatePage.value;
    if (url == null || !mounted) return;
    ReminderNotificationBus.appUpdatePage.value = null;
    _openTab(_ShellTab.home);
    ref.read(appUpdateLauncherProvider).open(url);
  }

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
    final skipPageAnim =
        MediaQuery.disableAnimationsOf(context) ||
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
    if (lumenUsesNativeGlass(context)) {
      // Barra do sistema: segue a aba de destino, sem reconstruir a cada
      // quadro da animação de página.
      return GlassNavBar(
        position: _index.toDouble(),
        selectedIndex: _index,
        onSelected: _onNavSelected,
        destinations: _destinations(l10n),
      );
    }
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
    // APK do site: versão nova vira notificação e lembretes; atualizado ou
    // dispensado, os lembretes saem.
    ref.listen<AsyncValue<AppUpdateOffer?>>(appUpdateOfferProvider, (_, next) {
      if (next is AsyncData<AppUpdateOffer?>) {
        syncAppUpdateNotifications(ref, next.value);
      }
    });
    // Hora de acordar ou de dormir mudou no Perfil (ou em Ajustes): remédios
    // de dormir e avisos que dependem do ritmo acompanham.
    ref.listen(
      userProfileProvider.select(
        (p) => (p.rhythm.sleepTime, p.rhythm.wakeTime),
      ),
      (previous, next) {
        if (previous != null && previous != next) onRhythmChanged(ref);
      },
    );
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
                      bottom: GlassNavBar.shellBottomOffset(context),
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

/// Soma de contadores: um toque em qualquer bus vira um valor novo.
class _MergedCounter extends ChangeNotifier implements ValueListenable<int> {
  _MergedCounter(this._sources) {
    for (final source in _sources) {
      source.addListener(notifyListeners);
    }
  }

  final List<ValueListenable<int>> _sources;

  @override
  int get value => _sources.fold(0, (sum, source) => sum + source.value);

  @override
  void dispose() {
    for (final source in _sources) {
      source.removeListener(notifyListeners);
    }
    super.dispose();
  }
}
