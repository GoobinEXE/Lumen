import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/localization/l10n_labels.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../domain/medication.dart';
import '../domain/medication_log.dart';
import 'providers/medication_providers.dart';
import 'widgets/add_medication_sheet.dart';
import 'widgets/medication_card.dart';
import '../../../core/widgets/glass_icon_button.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../core/widgets/lumen_fab.dart';

class MedicationsScreen extends ConsumerStatefulWidget {
  const MedicationsScreen({super.key});

  @override
  ConsumerState<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends ConsumerState<MedicationsScreen> {
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(todayMedicationLogsProvider.notifier).refreshAppleHealthDoses();
    });
  }

  Future<void> _importFromHealth() async {
    if (_importing) return;
    setState(() => _importing = true);
    final l10n = ref.read(appLocalizationsProvider);
    try {
      final available = await ref.read(appleHealthMedsAvailableProvider.future);
      if (!mounted) return;
      if (!available) {
        showGlassToast(context, l10n.importHealthUnavailable);
        return;
      }
      final count = await ref
          .read(todayMedicationLogsProvider.notifier)
          .importFromAppleHealth();
      if (!mounted) return;
      showGlassToast(
        context,
        count > 0 ? l10n.importHealthCount(count) : l10n.importHealthNone,
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final medsAsync = ref.watch(medicationsListProvider);
    final logsAsync = ref.watch(todayMedicationLogsProvider);

    return PopScope(
      canPop: true,
      child: Scaffold(
        extendBody: true,
        resizeToAvoidBottomInset: false,
        floatingActionButton: Padding(
          // Scaffold só limpa o home indicator; a cápsula da nav precisa
          // desta folga extra para o CTA não ficar atrás do vidro.
          padding: EdgeInsets.only(bottom: GlassNavBar.fabClearance(context)),
          child: LumenFab(
            onPressed: () => AddMedicationSheet.show(context),
            icon: AppIcons.add,
            label: l10n.newMedicationButton,
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              12,
              AppSpacing.screenH,
              GlassNavBar.reservedBottom(context) + 72,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.medsGuiltFreeTitle,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      tooltip: l10n.importFromHealthTooltip,
                      icon: AppIcons.health,
                      onPressed: _importing ? null : _importFromHealth,
                      child: _importing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.medsGuiltFreeSubtitle,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.mutedText(isDark),
                  ),
                ),

                const SizedBox(height: AppSpacing.section),
                _TodaySummary(logs: logsAsync.value ?? const []),
                const SizedBox(height: AppSpacing.section),

                Text(
                  l10n.dosesTodayTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),

                FadeSwap(
                  child: () {
                    if (logsAsync.isLoading || medsAsync.isLoading) {
                      return const SlotSkeleton(
                        key: ValueKey('doses-loading'),
                        height: 160,
                        bars: 3,
                      );
                    }
                    if (logsAsync.hasError) {
                      return Text(
                        key: const ValueKey('doses-error'),
                        l10n.errorLoadingDoses('${logsAsync.error}'),
                      );
                    }
                    final logs = logsAsync.value ?? [];
                    final meds = medsAsync.value ?? [];
                    final medsById = {for (final med in meds) med.id: med};
                    final doses = <({Medication med, MedicationLog log})>[
                      for (final log in logs)
                        if (medsById[log.medicationId] != null)
                          (med: medsById[log.medicationId]!, log: log),
                    ];
                    if (doses.isEmpty || meds.isEmpty) {
                      // Sem remédio, o vazio tem o botão de cadastrar; com
                      // remédio e sem dose hoje, só o aviso (o FAB cadastra).
                      return SizedBox(
                        key: const ValueKey('doses-empty'),
                        width: double.infinity,
                        child: GlassSurface(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: isDark ? 0.22 : 0.12,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  AppIcons.medicationFilled,
                                  size: 28,
                                  color: isDark
                                      ? AppColors.primaryLight
                                      : AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                l10n.noMedsScheduledToday,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (meds.isEmpty) ...[
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: () =>
                                      AddMedicationSheet.show(context),
                                  child: Text(l10n.registerFirstMedButton),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      key: const ValueKey('doses-data'),
                      shrinkWrap: true,
                      // Sem isso o ListView soma o recuo da barra de abas do
                      // MediaQuery e abre um buraco antes do Estoque.
                      padding: EdgeInsets.zero,
                      primary: false,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: doses.length,
                      itemBuilder: (_, index) {
                        final dose = doses[index];
                        // Aviso de estoque só no primeiro horário do remédio.
                        final firstOfMedication = doses
                            .take(index)
                            .every((other) => other.med.id != dose.med.id);
                        return MedicationCard(
                          key: ValueKey(dose.log.id),
                          medication: dose.med,
                          log: dose.log,
                          showRefillWarning: firstOfMedication,
                        );
                      },
                    );
                  }(),
                ),

                // Estoque só aparece com remédio cadastrado.
                if (medsAsync.value?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 24),

                  Text(
                    l10n.medsStockSectionTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),

                  FadeSwap(
                    child: medsAsync.when(
                      loading: () => const SlotSkeleton(
                        key: ValueKey('stock-loading'),
                        height: 48,
                        bars: 1,
                      ),
                      error: (err, stack) => const SizedBox(
                        key: ValueKey('stock-error'),
                        height: 48,
                      ),
                      data: (meds) {
                        return ListView.builder(
                          key: const ValueKey('stock-data'),
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          primary: false,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: meds.length,
                          itemBuilder: (_, index) {
                            final med = meds[index];
                            final isLow = med.needsRefillWarning;
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: index == meds.length - 1 ? 0 : 8,
                              ),
                              child: ListTile(
                                tileColor: isDark
                                    ? AppColors.cardDark
                                    : AppColors.cardLight,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.input,
                                  ),
                                  side: BorderSide(
                                    color: isLow
                                        ? AppColors.unstuck.withValues(
                                            alpha: 0.45,
                                          )
                                        : (isDark
                                              ? AppColors.cardBorderDark
                                              : AppColors.cardBorderLight),
                                  ),
                                ),
                                leading: Icon(
                                  AppIcons.forMedicationShape(med.shapeIcon),
                                  size: 22,
                                  color: isLow
                                      ? AppColors.unstuck
                                      : (isDark
                                            ? AppColors.primary
                                            : AppColors.primary),
                                ),
                                onTap: () => AddMedicationSheet.show(
                                  context,
                                  existing: med,
                                ),
                                title: Text(
                                  '${med.name} ${med.dosage}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  isLow
                                      ? l10n.medsRxAlertRemaining(
                                          med.remainingStock,
                                          medicationUnitsLabel(
                                            l10n,
                                            med.shapeIcon,
                                            med.remainingStock,
                                          ),
                                        )
                                      : l10n.medsStockCount(
                                          med.remainingStock,
                                          medicationUnitsLabel(
                                            l10n,
                                            med.shapeIcon,
                                            med.totalStock,
                                          ),
                                        ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isLow
                                        ? AppColors.unstuck
                                        : AppColors.mutedText(isDark),
                                    fontWeight: isLow ? FontWeight.bold : null,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(AppIcons.edit, size: 20),
                                      tooltip: l10n.editMedicationTooltip,
                                      onPressed: () => AddMedicationSheet.show(
                                        context,
                                        existing: med,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        AppIcons.delete,
                                        size: 20,
                                      ),
                                      tooltip: l10n.deleteMedConfirmButton,
                                      onPressed: () async {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: Text(
                                              l10n.deleteMedConfirmTitle,
                                            ),
                                            content: Text(
                                              l10n.deleteMedConfirmBody(
                                                med.name,
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: Text(l10n.cancelButton),
                                              ),
                                              ElevatedButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: Text(
                                                  l10n.deleteMedConfirmButton,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirmed != true ||
                                            !context.mounted) {
                                          return;
                                        }
                                        await ref
                                            .read(
                                              todayMedicationLogsProvider
                                                  .notifier,
                                            )
                                            .deleteMedication(med.id);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumo do dia no topo: quantas doses foram tomadas, a próxima e uma
/// barra com um trecho por dose. Só dado real; o efeito de cada dose fica no
/// próprio card.
class _TodaySummary extends ConsumerWidget {
  const _TodaySummary({required this.logs});

  final List<MedicationLog> logs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (logs.isEmpty) return const SizedBox.shrink();
    final l10n = ref.watch(appLocalizationsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeFormat = DateFormat.Hm(l10n.localeName);
    final sorted = [...logs]
      ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    final taken = sorted.where((log) => log.isTaken).length;
    MedicationLog? next;
    for (final log in sorted) {
      if (!log.isTaken && !log.skipped) {
        next = log;
        break;
      }
    }
    final muted = AppColors.mutedText(isDark);
    final rail = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);

    return Semantics(
      container: true,
      label: [
        l10n.medsTodaySummary(taken, sorted.length),
        if (next != null)
          l10n.medsNextDoseAt(timeFormat.format(next.scheduledTime)),
      ].join(', '),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(
                    l10n.medsTodaySummary(taken, sorted.length),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    next == null
                        ? l10n.medsNoDoseLeftToday
                        : l10n.medsNextDoseAt(
                            timeFormat.format(next.scheduledTime),
                          ),
                    style: TextStyle(
                      fontSize: kMinBodySecondary,
                      color: muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < sorted.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: sorted[i].isTaken
                            ? AppColors.primary
                            : sorted[i].skipped
                            ? AppColors.unstuck.withValues(alpha: 0.45)
                            : rail,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
