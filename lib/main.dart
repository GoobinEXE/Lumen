import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/localization/locale_provider.dart';
import 'core/providers.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/lumen_glass_level.dart';
import 'core/theme/lumen_glass_style.dart';
import 'core/theme/theme_mode_provider.dart';
import 'app/lumen_shell.dart';
import 'features/profile/presentation/profile_photo.dart';
import 'core/notifications/local_notifications_background.dart';
import 'core/notifications/local_notifications_host.dart';
import 'features/medications/service/medication_reminder_service.dart';
import 'features/tasks/service/task_reminder_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A fonte do PDF (Noto Sans) é OFL: a licença vai junto em Sobre › Licenças.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Noto Sans'], text);
  });

  // Inicializa SharedPreferences para armazenamento local offline-first
  final sharedPreferences = await SharedPreferences.getInstance();
  LocalNotificationsHost.bindBackground(localNotificationsBackground);
  // Handlers antes do consumeLaunch — cold start aplica taken/complete.
  LocalNotificationsHost.medicationHandler = (response, {required notifyUi}) =>
      MedicationReminderService.handleResponse(response, notifyUi: notifyUi);
  LocalNotificationsHost.taskHandler = (response, {required notifyUi}) =>
      TaskReminderService.handleResponse(response, notifyUi: notifyUi);
  await LocalNotificationsHost.consumeLaunch();
  await LocalNotificationsHost.consumeSystemAlarmTaps(notifyUi: false);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const LumenApp(),
    ),
  );
}

class LumenApp extends ConsumerStatefulWidget {
  const LumenApp({super.key});

  @override
  ConsumerState<LumenApp> createState() => _LumenAppState();
}

class _LumenAppState extends ConsumerState<LumenApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Foto tirada enquanto o Android fechou o app (memória baixa).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      recoverLostProfilePhoto(
        ProviderScope.containerOf(context, listen: false),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    ref.invalidate(activeLocaleProvider);
    setState(() {});
  }

  @override
  void didChangePlatformBrightness() {
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(lumenGlassAccessibilityProvider.notifier).refresh();
    }
  }

  Brightness _resolveBrightness(ThemeMode mode, Brightness platform) {
    return switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platform,
    };
  }

  static const _localizationsDelegates = [
    AppLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  Locale? _resolveLocale(List<Locale>? locales, Iterable<Locale> supported) {
    if (locales == null || locales.isEmpty) {
      return resolveSupportedLocale();
    }
    return resolveSupportedLocale(locales.first);
  }

  @override
  Widget build(BuildContext context) {
    final activeLocale = ref.watch(activeLocaleProvider);
    final l10n = ref.watch(appLocalizationsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final brightness = _resolveBrightness(themeMode, platformBrightness);

    final glassA11y =
        ref.watch(lumenGlassAccessibilityProvider).valueOrNull ??
        const LumenGlassAccessibility();

    if (lumenUsesLiquidGlass()) {
      final materialTheme = AppTheme.iosEngineTheme(brightness: brightness);
      return CupertinoApp(
        title: l10n.appTitle,
        debugShowCheckedModeBanner: false,
        theme: CupertinoThemeData(
          brightness: brightness,
          primaryColor: AppColors.primary,
          scaffoldBackgroundColor: brightness == Brightness.dark
              ? AppColors.backgroundDark
              : AppColors.backgroundLight,
          barBackgroundColor: Colors.transparent,
          textTheme: CupertinoTextThemeData(
            primaryColor: brightness == Brightness.dark
                ? AppColors.textLight
                : AppColors.textDark,
          ),
        ),
        locale: activeLocale,
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: _resolveLocale,
        localizationsDelegates: _localizationsDelegates,
        builder: (context, child) {
          final level = resolveLumenGlassLevel(
            reduceTransparency: glassA11y.reduceTransparency,
            highContrast:
                MediaQuery.highContrastOf(context) || glassA11y.highContrast,
          );
          return Theme(
            data: materialTheme,
            child: LumenGlassScope(
              level: level,
              reduceTransparency: glassA11y.reduceTransparency,
              child: DefaultTextStyle(
                style: materialTheme.textTheme.bodyMedium!,
                child: Material(
                  type: MaterialType.transparency,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          );
        },
        // Liquid Glass nativo some atrás de gavetas e diálogos da raiz.
        navigatorObservers: [CNTabBarRouteObserver()],
        home: const LumenShell(),
      );
    }

    return MaterialApp(
      title: l10n.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.androidTheme(brightness: Brightness.light),
      darkTheme: AppTheme.androidTheme(brightness: Brightness.dark),
      themeMode: themeMode,
      locale: activeLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: _resolveLocale,
      localizationsDelegates: _localizationsDelegates,
      home: const LumenShell(),
    );
  }
}
