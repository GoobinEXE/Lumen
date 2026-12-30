import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../integrations/sleep_signals/sleep_signal_store.dart';
import '../../../integrations/sleep_signals/sleep_signals_platform.dart';
import '../../profile/data/user_profile_repository.dart';
import '../../routine_mood/domain/day_closing.dart';

final sleepSignalsPlatformProvider = Provider<SleepSignalsPlatform>(
  (ref) => SleepSignalsPlatform(),
);

/// O que o aparelho oferece agora (detecção de sono, modo Hora de dormir).
/// A volta ao app recarrega: a pessoa pode ter liberado um acesso em Ajustes.
final sleepSignalsStatusProvider = FutureProvider<SleepSignalsStatus>(
  (ref) => ref.watch(sleepSignalsPlatformProvider).status(),
);

/// Pedidos de tela dos atalhos do sistema.
const windDownRoute = 'windDown';
const closeDayRoute = 'closeDay';

/// Traz os sinais que chegaram com o app fechado (Foco Sono, atalho "Fui
/// dormir", detecção de sono do Android), recalcula o dia do Lumen quando
/// uma noite nova aparece e abre a tela que um atalho pediu. Roda na
/// abertura, na volta ao app e quando a ponte avisa que chegou sinal.
Future<void> syncSleepSignals(WidgetRef ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final inbox = await ref.read(sleepSignalsPlatformProvider).takeInbox();
  await recordSleepSignals(prefs, inbox.signals);
  if (await rememberSleepFromSignals(prefs)) {
    ref.invalidate(lumenDayClockProvider);
  }
  switch (inbox.route) {
    case windDownRoute:
      ReminderNotificationBus.requestOpenCheckIn();
    case closeDayRoute:
      final today = ref.read(lumenTodayProvider);
      final offer = dayClosingOffer(
        now: DateTime.now(),
        today: today,
        entries: await ref.read(moodRepositoryProvider).getAllEntries(),
        sleepTime: ref.read(userProfileProvider).rhythm.sleepTime,
      );
      // De manhã, com a noite sem fechamento, o atalho fecha ontem.
      final day = offer?.kind == DayClosingOfferKind.closeYesterday
          ? offer!.day
          : today;
      ReminderNotificationBus.requestOpenCheckIn(closingDay: day);
  }
}

/// A hora de dormir ou de acordar mudou: o modo "Hora de dormir" do Android,
/// se ligado, passa a usar os horários novos.
Future<void> refreshBedtimeMode(WidgetRef ref) async {
  final platform = ref.read(sleepSignalsPlatformProvider);
  final status = await platform.status();
  if (!status.bedtimeModeEnabled) return;
  final rhythm = ref.read(userProfileProvider).rhythm;
  await platform.configureBedtimeMode(
    enabled: true,
    sleepTime: rhythm.sleepTime,
    wakeTime: rhythm.wakeTime,
    name: ref.read(appLocalizationsProvider).bedtimeModeName,
  );
  ref.invalidate(sleepSignalsStatusProvider);
}
