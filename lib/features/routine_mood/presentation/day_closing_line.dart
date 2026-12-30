import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../check_in_reminders/data/check_in_reminder_prefs.dart';
import '../../check_in_reminders/domain/check_in_reminder_settings.dart';
import '../../profile/data/user_profile_repository.dart';
import '../domain/day_closing.dart';
import 'check_in_sheet.dart';

/// Abre a gaveta do check-in que fecha [day] e avisa quando salvou.
Future<void> openDayClosing(BuildContext context, DateTime day) async {
  final l10n = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(appLocalizationsProvider);
  HapticFeedback.selectionClick();
  final saved = await CheckInSheet.show(context, valence: 3, closingDay: day);
  if (saved == true && context.mounted) {
    showGlassToast(context, l10n.dayClosingSaved);
  }
}

/// Linha do Check-in no Dia: "Fechar o dia" à noite, "Fechar ontem" de
/// manhã quando o dia anterior ficou aberto, e a hora do fechamento depois.
class DayClosingLine extends ConsumerWidget {
  const DayClosingLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final l10n = ref.watch(appLocalizationsProvider);
    final reminders = ref.watch(checkInReminderSettingsProvider);
    final offer = dayClosingOffer(
      now: DateTime.now(),
      today: ref.watch(lumenTodayProvider),
      entries: ref.watch(moodEntriesProvider).value ?? const [],
      sleepTime: ref.watch(
        userProfileProvider.select((p) => p.rhythm.sleepTime),
      ),
      offerYesterdayAlways:
          reminders.enabled && closingIsNextMorning(reminders),
    );
    if (offer == null) return const SizedBox.shrink();

    if (offer.kind == DayClosingOfferKind.closed) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline_rounded, size: 18, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.dayClosedAt(
                  DateFormat.Hm(l10n.localeName).format(offer.closedAt!),
                ),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      );
    }

    final yesterday = offer.kind == DayClosingOfferKind.closeYesterday;
    final title = yesterday
        ? l10n.dayClosingYesterdayAction
        : l10n.dayClosingAction;
    final hint = yesterday
        ? l10n.dayClosingYesterdayHint(
            DateFormat.EEEE(l10n.localeName).format(offer.day),
          )
        : l10n.dayClosingActionHint;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        button: true,
        label: title,
        hint: hint,
        excludeSemantics: true,
        child: InkWell(
          onTap: () => openDayClosing(context, offer.day),
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTapTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(AppIcons.sleep, size: 20, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          hint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                            fontSize: kMinBodySecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(AppIcons.chevron, size: 20, color: muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Atende o toque no aviso de fechamento: abre a gaveta do dia pedido,
/// salvo se ele já foi fechado. Fica montado no Dia, sem tamanho.
class DayClosingRequestListener extends ConsumerStatefulWidget {
  const DayClosingRequestListener({super.key});

  @override
  ConsumerState<DayClosingRequestListener> createState() =>
      _DayClosingRequestListenerState();
}

class _DayClosingRequestListenerState
    extends ConsumerState<DayClosingRequestListener> {
  @override
  void initState() {
    super.initState();
    ReminderNotificationBus.dayClosing.addListener(_onRequest);
    // Pedido que chegou antes do Dia montar (app aberto pelo aviso).
    if (ReminderNotificationBus.dayClosing.value != null) _onRequest();
  }

  @override
  void dispose() {
    ReminderNotificationBus.dayClosing.removeListener(_onRequest);
    super.dispose();
  }

  void _onRequest() {
    final day = ReminderNotificationBus.dayClosing.value;
    if (day == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || ReminderNotificationBus.dayClosing.value == null) return;
      ReminderNotificationBus.dayClosing.value = null;
      final entries = await ref.read(moodRepositoryProvider).getAllEntries();
      final closed = entries.any(
        (e) =>
            e.isDayClosing &&
            e.day.year == day.year &&
            e.day.month == day.month &&
            e.day.day == day.day,
      );
      if (closed || !mounted) return;
      await openDayClosing(context, day);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
