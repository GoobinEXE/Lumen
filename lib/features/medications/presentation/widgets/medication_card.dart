import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/localization/l10n_labels.dart';
import '../../../../core/localization/locale_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/glass_surface.dart';
import '../../../../core/theme/responsive.dart';
import '../../../../core/widgets/async_placeholders.dart';
import '../../../../core/widgets/glass_toast.dart';
import '../../../therapist_export/data/therapist_contact_repository.dart';
import '../../../therapist_export/domain/care_contact.dart';
import '../../../therapist_export/presentation/care_contact_picker.dart';
import '../../../therapist_export/service/whatsapp_text_formatter.dart';
import '../../domain/medication.dart';
import '../../domain/medication_catalog.dart';
import '../../domain/medication_log.dart';
import '../providers/medication_providers.dart';
import 'continuous_effect_row.dart';
import 'efficacy_window_bar.dart';

class MedicationCard extends ConsumerStatefulWidget {
  final Medication medication;
  final MedicationLog log;

  /// Aviso de estoque com Pedir receita. A lista liga só no primeiro horário
  /// de cada remédio, para o aviso não se repetir.
  final bool showRefillWarning;

  const MedicationCard({
    super.key,
    required this.medication,
    required this.log,
    this.showRefillWarning = true,
  });

  @override
  ConsumerState<MedicationCard> createState() => _MedicationCardState();
}

class _MedicationCardState extends ConsumerState<MedicationCard> {
  bool _busyTaken = false;
  bool _busySnooze = false;
  bool _busyRefill = false;

  Medication get medication => widget.medication;
  MedicationLog get log => widget.log;

  Future<void> _markTaken() async {
    if (_busyTaken || _busySnooze) return;
    HapticFeedback.lightImpact();
    setState(() => _busyTaken = true);
    final l10n = ref.read(appLocalizationsProvider);
    final timeFormat = DateFormat.Hm(l10n.localeName);
    try {
      await ref.read(todayMedicationLogsProvider.notifier).markTaken(log.id);
      if (!mounted) return;
      showGlassToast(
        context,
        l10n.medTakenRegisteredSnack(
          medication.name,
          timeFormat.format(DateTime.now()),
        ),
        duration: const Duration(seconds: 2),
      );
    } finally {
      if (mounted) setState(() => _busyTaken = false);
    }
  }

  /// Dose marcada por engano volta a pendente (e o estoque, se foi tomada).
  Future<void> _undo() async {
    if (_busyTaken || _busySnooze) return;
    HapticFeedback.lightImpact();
    setState(() => _busyTaken = true);
    final l10n = ref.read(appLocalizationsProvider);
    final wasTaken = log.isTaken;
    try {
      final undone = await ref
          .read(todayMedicationLogsProvider.notifier)
          .undo(log.id);
      if (!mounted || !undone) return;
      showGlassToast(
        context,
        wasTaken ? l10n.medUndoTakenSnack : l10n.medUndoSkippedSnack,
        duration: const Duration(seconds: 2),
      );
    } finally {
      if (mounted) setState(() => _busyTaken = false);
    }
  }

  Future<void> _snooze() async {
    if (_busyTaken || _busySnooze) return;
    HapticFeedback.lightImpact();
    setState(() => _busySnooze = true);
    final l10n = ref.read(appLocalizationsProvider);
    try {
      await ref
          .read(todayMedicationLogsProvider.notifier)
          .snooze(log.id, medication.name, minutes: 15);
      if (!mounted) return;
      showGlassToast(
        context,
        l10n.snooze15mSnack,
        duration: const Duration(seconds: 2),
      );
    } finally {
      if (mounted) setState(() => _busySnooze = false);
    }
  }

  /// Pedido de receita pelo WhatsApp do psiquiatra; sem contato com telefone,
  /// o texto vai para o compartilhar do sistema.
  Future<void> _requestRefill() async {
    if (_busyRefill) return;
    HapticFeedback.selectionClick();
    setState(() => _busyRefill = true);
    final l10n = ref.read(appLocalizationsProvider);
    final message = l10n.refillRequestMessage(
      '${medication.name} ${medication.dosage}'.trim(),
      medication.remainingStock,
    );
    try {
      final contacts = refillRequestContacts(
        ref.read(therapistContactRepositoryProvider).listContacts(),
      );
      if (contacts.isEmpty) {
        await SharePlus.instance.share(
          ShareParams(text: message, subject: l10n.refillRequestShareSubject),
        );
        return;
      }
      final contact = await pickCareContact(context, l10n, contacts);
      if (contact == null || !mounted) return;
      final sent = await WhatsappTextFormatter.sendToWhatsApp(
        messageText: message,
        phoneNumber: contact.phone,
      );
      if (!sent) {
        await Clipboard.setData(ClipboardData(text: message));
        if (mounted) showGlassToast(context, l10n.textCopiedWhatsAppHint);
      }
    } finally {
      if (mounted) setState(() => _busyRefill = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final narrow = isNarrow(context);
    final timeFormat = DateFormat.Hm(l10n.localeName);

    final isTaken = log.isTaken;
    final isSkipped = log.skipped;
    final isSnoozed = !isSkipped && log.isSnoozed;
    final fromHealth = log.source == MedicationLogSource.appleHealth;
    final actionsBusy = _busyTaken || _busySnooze;
    final catalogEntry = medication.catalogEntry;
    final doseProfile = catalogEntry?.doseProfile;
    final continuousProfile = catalogEntry?.continuousProfile;

    final takeButton = Semantics(
      button: true,
      label: l10n.takeNowButton,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          minimumSize: const Size(0, 56),
        ),
        onPressed: actionsBusy ? null : _markTaken,
        icon: _busyTaken
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.check, size: 18),
        label: Text(
          l10n.takeNowButton,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );

    final snoozeButton = Semantics(
      button: true,
      label: l10n.snooze15mButton,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.mutedText(isDark),
          padding: const EdgeInsets.symmetric(vertical: 12),
          minimumSize: const Size(0, kMinTapTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
        ),
        onPressed: actionsBusy ? null : _snooze,
        child: BusyButtonChild(
          busy: _busySnooze,
          spinnerColor: AppColors.mutedText(isDark),
          spinnerSize: 18,
          label: Text(
            l10n.snooze15mButton,
            style: const TextStyle(fontSize: kMinBodySecondary),
          ),
        ),
      ),
    );

    final scheduledTimeLabel = timeFormat.format(log.scheduledTime);
    final skipButton = Semantics(
      button: true,
      label: l10n.skipDoseTooltip(scheduledTimeLabel),
      child: IconButton(
        tooltip: l10n.skipDoseTooltip(scheduledTimeLabel),
        constraints: const BoxConstraints(
          minWidth: kMinTapTarget,
          minHeight: kMinTapTarget,
        ),
        icon: const Icon(
          Icons.close_rounded,
          size: 20,
          color: AppColors.textMuted,
        ),
        onPressed: actionsBusy
            ? null
            : () => _showSkipDialog(context, ref, scheduledTimeLabel),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassSurface(
        lite: true,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isTaken
                        ? AppColors.primary.withValues(alpha: 0.15)
                        : (isSnoozed
                              ? AppColors.warning.withValues(alpha: 0.15)
                              : AppColors.accent.withValues(alpha: 0.12)),
                    borderRadius: BorderRadius.circular(AppRadii.input),
                  ),
                  child: Icon(
                    AppIcons.forMedicationShape(medication.shapeIcon),
                    size: 24,
                    color: isTaken
                        ? AppColors.primary
                        : (isSnoozed ? AppColors.warning : AppColors.accent),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              medication.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              // Cor explícita: o texto herdado saía cinza e
                              // parecia desativado, no claro e no escuro.
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: isDark
                                    ? AppColors.textLight
                                    : AppColors.textDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Largura própria com teto: a etiqueta encosta no
                          // fim da linha e o nome fica com o resto.
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 132),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.surfaceContainerHighestDark
                                    : AppColors.surfaceContainerHighestLight,
                                borderRadius: BorderRadius.circular(
                                  AppRadii.chip,
                                ),
                              ),
                              child: Text(
                                medication.dosage,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: kMinBodySecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (medication.instructions.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          medication.instructions,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: kMinBodySecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isTaken
                    ? AppColors.primarySoft.withValues(
                        alpha: isDark ? 0.2 : 0.8,
                      )
                    : (isSnoozed
                          ? AppColors.warning.withValues(
                              alpha: isDark ? 0.15 : 0.12,
                            )
                          : (isDark
                                ? AppColors.surfaceContainerDark
                                : AppColors.surfaceContainerLight)),
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(
                  color: isTaken
                      ? AppColors.primary.withValues(alpha: 0.4)
                      : (isSnoozed
                            ? AppColors.warning.withValues(alpha: 0.5)
                            : Colors.transparent),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isTaken
                        ? Icons.check_circle_rounded
                        : (isSnoozed
                              ? Icons.snooze_rounded
                              : Icons.schedule_rounded),
                    size: 18,
                    color: isTaken
                        ? AppColors.primary
                        : (isSnoozed ? AppColors.warning : AppColors.textMuted),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isTaken
                          ? (fromHealth
                                ? l10n.takenInHealthAt(
                                    timeFormat.format(log.takenAt!),
                                  )
                                : l10n.takenTodayAt(
                                    timeFormat.format(log.takenAt!),
                                  ))
                          : (isSkipped
                                ? (fromHealth
                                      ? l10n.doseSkippedInHealth
                                      : l10n.doseSkippedStatus)
                                : (isSnoozed
                                      ? l10n.snoozedUntilTime(
                                          timeFormat.format(log.snoozedUntil!),
                                        )
                                      : l10n.pendingScheduled(
                                          timeFormat.format(log.scheduledTime),
                                        ))),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isTaken
                            ? AppColors.primary
                            : (isSnoozed ? AppColors.warning : null),
                      ),
                    ),
                  ),
                  Text(
                    medicationUnitsLabel(
                      l10n,
                      medication.shapeIcon,
                      medication.remainingStock,
                    ),
                    style: TextStyle(
                      fontSize: kMinBodySecondary,
                      fontWeight: FontWeight.w600,
                      color: medication.needsRefillWarning
                          ? AppColors.unstuck
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: widget.showRefillWarning && medication.needsRefillWarning
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.only(left: 10, right: 2),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.unstuck.withValues(alpha: 0.16)
                              : AppColors.unstuckSoft,
                          borderRadius: BorderRadius.circular(AppRadii.input),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.inventory_2_outlined,
                                    size: 14,
                                    color: AppColors.unstuck,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    medication.remainingStock <= 0
                                        ? l10n.controlledRxRemainingAlert(0)
                                        : l10n.medStockLowAlert,
                                    style: const TextStyle(
                                      fontSize: kMinBodySecondary,
                                      color: AppColors.unstuck,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Semantics(
                              button: true,
                              label:
                                  '${l10n.refillRequestButton}, ${medication.name}',
                              excludeSemantics: true,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.unstuck,
                                  minimumSize: const Size(0, kMinTapTarget),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                onPressed: _busyRefill ? null : _requestRefill,
                                icon: _busyRefill
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.unstuck,
                                        ),
                                      )
                                    : const Icon(AppIcons.chat, size: 16),
                                label: Text(
                                  l10n.refillRequestButton,
                                  style: const TextStyle(
                                    fontSize: kMinBodySecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            // Resolvida antes da hora: o aviso de hoje não toca mais.
            if (log.isSettled &&
                medication.active &&
                log.scheduledTime.isAfter(DateTime.now()))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.medReminderCanceledForDose(scheduledTimeLabel),
                  style: TextStyle(
                    fontSize: kMinBodySecondary,
                    height: 1.35,
                    color: AppColors.mutedText(isDark),
                  ),
                ),
              ),

            // "Vou tomar" no aviso: a dose espera o toque em Tomar.
            if (log.awaitsConfirmation && !isTaken && !isSkipped)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(
                      alpha: isDark ? 0.18 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.input),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.hourglass_top_rounded,
                        size: 14,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.medDoseAwaitingConfirm(
                            timeFormat.format(log.acknowledgedAt!),
                          ),
                          style: TextStyle(
                            fontSize: kMinBodySecondary,
                            height: 1.35,
                            color: isDark
                                ? AppColors.textLight
                                : AppColors.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: isSkipped
                  ? const SizedBox.shrink(key: ValueKey('skipped'))
                  : ConstrainedBox(
                      key: ValueKey(isTaken ? 'efficacy' : 'actions'),
                      constraints: BoxConstraints(
                        minHeight: isTaken && doseProfile == null ? 0 : 56,
                      ),
                      child: isTaken
                          ? (doseProfile == null
                                ? const SizedBox.shrink()
                                : EfficacyWindowBar(
                                    log: log,
                                    profile: doseProfile,
                                    durationHours:
                                        medication.effectDurationHours,
                                    isStimulant:
                                        medication.effectiveCategory ==
                                        MedicationCategory.adhdStimulant,
                                  ))
                          : (narrow
                                ? Column(
                                    children: [
                                      SizedBox(
                                        width: double.infinity,
                                        child: takeButton,
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(child: snoozeButton),
                                          const SizedBox(width: 4),
                                          skipButton,
                                        ],
                                      ),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      Expanded(flex: 3, child: takeButton),
                                      const SizedBox(width: 8),
                                      Expanded(flex: 2, child: snoozeButton),
                                      const SizedBox(width: 4),
                                      skipButton,
                                    ],
                                  )),
                    ),
            ),
            // Contínuo: constância uma vez por remédio, no primeiro horário.
            if (continuousProfile != null && widget.showRefillWarning)
              ContinuousEffectRow(
                medication: medication,
                profile: continuousProfile,
              ),
            if (log.canUndo)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Semantics(
                  button: true,
                  label: isTaken
                      ? l10n.medUndoTakenSemantics(medication.name)
                      : l10n.medUndoSkippedSemantics(medication.name),
                  excludeSemantics: true,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, kMinTapTarget),
                      foregroundColor: isDark
                          ? AppColors.textLight
                          : AppColors.textDark,
                    ),
                    onPressed: actionsBusy ? null : _undo,
                    icon: const Icon(AppIcons.undo, size: 16),
                    label: Text(
                      isTaken ? l10n.medUndoTaken : l10n.medUndoSkipped,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showSkipDialog(
    BuildContext context,
    WidgetRef ref,
    String scheduledTimeLabel,
  ) {
    final l10n = ref.read(appLocalizationsProvider);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.skipDoseDialogTitle(scheduledTimeLabel)),
        content: Text(l10n.skipDoseDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancelButton),
          ),
          ElevatedButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              ref
                  .read(todayMedicationLogsProvider.notifier)
                  .skip(log.id, l10n.skipReasonVoluntary);
              Navigator.pop(ctx);
            },
            child: Text(l10n.skipDoseConfirmButton),
          ),
        ],
      ),
    );
  }
}
