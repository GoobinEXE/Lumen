import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_chip.dart';
import '../../calendar/presentation/day_digest_providers.dart';
import '../../medications/presentation/widgets/system_time_picker.dart';
import '../data/user_profile_repository.dart';
import '../domain/care_context.dart';
import '../domain/daily_rhythm.dart';
import '../domain/lumen_usage.dart';
import '../domain/neurodivergence.dart';
import '../domain/user_profile.dart';
import 'neurodivergence_picker.dart';
import 'profile_labels.dart';

/// Desde quando há registro e quantos dias têm algum (neutro, sem meta).
final lumenUsageProvider = FutureProvider<LumenUsage?>((ref) async {
  final days = await ref.watch(markedHistoryDaysProvider.future);
  return LumenUsage.fromDays(days);
});

Map<int, String> weekdayShortLabels(AppLocalizations l10n) => {
  DateTime.monday: l10n.weekdayMonShort,
  DateTime.tuesday: l10n.weekdayTueShort,
  DateTime.wednesday: l10n.weekdayWedShort,
  DateTime.thursday: l10n.weekdayThuShort,
  DateTime.friday: l10n.weekdayFriShort,
  DateTime.saturday: l10n.weekdaySatShort,
  DateTime.sunday: l10n.weekdaySunShort,
};

String _timeText(BuildContext context, String hhmm) {
  final parsed = DailyRhythm.parseTime(hhmm);
  if (parsed == null) return hhmm;
  return MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay(hour: parsed.$1, minute: parsed.$2),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
}

/// Título de seção do Perfil, no mesmo estilo dos Ajustes.
class ProfileSectionLabel extends StatelessWidget {
  const ProfileSectionLabel({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.mutedText(isDark),
          ),
        ),
      ),
    );
  }
}

/// Pílula de leitura (sem toque), igual às do cartão do perfil.
class ProfileInfoPill extends StatelessWidget {
  const ProfileInfoPill({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final muted = AppColors.mutedText(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: isDark ? AppColors.cardBorderDark : AppColors.cardBorderLight,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card tocável de um bloco do Perfil: explicação, conteúdo e seta.
class _BlockCard extends StatelessWidget {
  const _BlockCard({
    required this.subtitle,
    required this.child,
    required this.onTap,
    required this.semanticsLabel,
  });

  final String subtitle;
  final Widget child;
  final VoidCallback onTap;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.card),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 12),
                  child,
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(AppIcons.forward, size: 16, color: muted),
          ],
        ),
      ),
    );
  }
}

class _EmptyPrompt extends StatelessWidget {
  const _EmptyPrompt({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text,
      style: TextStyle(
        color: isDark ? AppColors.primaryLight : AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Seu acompanhamento

class ProfileCareSection extends ConsumerWidget {
  const ProfileCareSection({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final care = profile.careContext;

    final answer = care.neurodivergenceAnswer;
    final declared = care.declaredNeurodivergences;
    final presentation = care.visiblePresentation;
    final pills = <Widget>[
      if (answer != null && declared.isEmpty)
        ProfileInfoPill(
          icon: AppIcons.brain,
          label: neurodivergenceAnswerLabel(l10n, answer),
        ),
      for (final value in declared)
        ProfileInfoPill(
          icon: AppIcons.brain,
          label: neurodivergenceLabel(l10n, value),
        ),
      if (care.status != null)
        ProfileInfoPill(
          icon: AppIcons.health,
          label: careStatusLabel(l10n, care.status!),
        ),
      if (presentation != null)
        ProfileInfoPill(
          icon: AppIcons.brain,
          label: carePresentationLabel(l10n, presentation),
        ),
      if (care.sinceYear != null)
        ProfileInfoPill(
          icon: AppIcons.calendar,
          label: l10n.profileCareSinceValue(care.sinceYear!),
        ),
    ];
    final note = care.trimmedNote;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSectionLabel(text: l10n.profileCareTitle),
        _BlockCard(
          subtitle: l10n.profileCareSubtitle,
          semanticsLabel: l10n.profileCareTitle,
          onTap: () => showLumenSheet<void>(
            context: context,
            builder: (_) => CareEditSheet(profile: profile),
          ),
          child: care.isEmpty
              ? _EmptyPrompt(text: l10n.profileCareEmpty)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (pills.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: pills),
                    if (note != null) ...[
                      if (pills.isNotEmpty) const SizedBox(height: 10),
                      Text(
                        note,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: isDark
                              ? AppColors.textLight
                              : AppColors.textDark,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class CareEditSheet extends ConsumerStatefulWidget {
  const CareEditSheet({super.key, required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<CareEditSheet> createState() => _CareEditSheetState();
}

class _CareEditSheetState extends ConsumerState<CareEditSheet> {
  late NeurodivergenceAnswer? _answer;
  late Set<Neurodivergence> _neurodivergences;
  late CareStatus? _status;
  late CarePresentation? _presentation;
  late final TextEditingController _year;
  late final TextEditingController _note;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final care = widget.profile.careContext;
    _answer = care.neurodivergenceAnswer;
    _neurodivergences = care.neurodivergences;
    _status = care.status;
    _presentation = care.presentation;
    _year = TextEditingController(text: care.sinceYear?.toString() ?? '');
    _note = TextEditingController(text: care.note ?? '');
  }

  @override
  void dispose() {
    _year.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Situação e ano valem para quem marcou alguma neurodivergência, ou para
  /// o perfil salvo antes da pergunta existir.
  bool get _showsDetails => _answer == null || _answer!.opensList;

  /// O tipo é do TDAH: aparece com TDAH marcado, ou no perfil antigo que já
  /// tinha um tipo salvo.
  bool get _showsPresentation {
    if (_answer == null) return _presentation != null;
    return _answer!.opensList &&
        _neurodivergences.contains(Neurodivergence.adhd);
  }

  /// Null = campo vazio; -1 = valor inválido.
  int? get _parsedYear {
    final raw = _year.text.trim();
    if (raw.isEmpty) return null;
    final year = int.tryParse(raw);
    if (year == null || !CareContext.isValidYear(year)) return -1;
    return year;
  }

  Future<void> _save() async {
    final year = _parsedYear;
    if (_saving || year == -1) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    final note = _note.text.trim();
    final details = _showsDetails;
    final care = CareContext(
      neurodivergenceAnswer: _answer,
      neurodivergences: _answer?.opensList == true
          ? _neurodivergences
          : const {},
      status: details ? _status : null,
      presentation: _showsPresentation ? _presentation : null,
      sinceYear: details ? year : null,
      note: note.isEmpty ? null : note,
    );
    try {
      await ref
          .read(userProfileProvider.notifier)
          .updateProfile(widget.profile.copyWith(careContext: care));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final yearInvalid = _showsDetails && _parsedYear == -1;

    return GlassSheet(
      footer: FilledButton(
        onPressed: _saving || yearInvalid ? null : _save,
        child: BusyButtonChild(
          busy: _saving,
          label: Text(l10n.profileEditSave),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.profileCareTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.profileCareSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.section),
          NeurodivergencePicker(
            l10n: l10n,
            answer: _answer,
            selected: _neurodivergences,
            showHint: false,
            onAnswer: (value) => setState(() => _answer = value),
            onSelected: (value) => setState(() => _neurodivergences = value),
          ),
          if (_showsDetails) ...[
            const SizedBox(height: AppSpacing.section),
            Text(
              l10n.profileCareStatusLabel,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final status in CareStatus.values)
                  GlassChip(
                    label: careStatusLabel(l10n, status),
                    selected: _status == status,
                    onTap: () => setState(() => _status = status),
                  ),
                GlassChip(
                  label: l10n.careStatusNotInformed,
                  selected: _status == null,
                  onTap: () => setState(() => _status = null),
                ),
              ],
            ),
            if (_showsPresentation) ...[
              const SizedBox(height: AppSpacing.section),
              Text(
                l10n.profileCarePresentationLabel,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in CarePresentation.values)
                    GlassChip(
                      label: carePresentationLabel(l10n, value),
                      selected: _presentation == value,
                      onTap: () => setState(() => _presentation = value),
                    ),
                  GlassChip(
                    label: l10n.carePresentationNotInformed,
                    selected: _presentation == null,
                    onTap: () => setState(() => _presentation = null),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.section),
            TextField(
              controller: _year,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.profileCareSinceLabel,
                errorText: yearInvalid
                    ? l10n.profileCareSinceInvalid(
                        CareContext.minYear,
                        DateTime.now().year,
                      )
                    : null,
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 5,
            maxLength: 280,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.profileCareNoteLabel,
              hintText: l10n.profileCareNoteHint,
            ),
          ),
          Text(
            l10n.profileCareNoteIntimate,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Seu ritmo

class ProfileRhythmSection extends ConsumerWidget {
  const ProfileRhythmSection({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final rhythm = profile.rhythm;
    final labels = weekdayShortLabels(l10n);
    final planned = rhythm.plannedSleepMinutes;

    final pills = <Widget>[
      if (rhythm.wakeTime != null)
        ProfileInfoPill(
          icon: AppIcons.sunrise,
          label: l10n.profileRhythmWakeValue(
            _timeText(context, rhythm.wakeTime!),
          ),
        ),
      if (rhythm.sleepTime != null)
        ProfileInfoPill(
          icon: AppIcons.sleep,
          label: l10n.profileRhythmSleepValue(
            _timeText(context, rhythm.sleepTime!),
          ),
        ),
      if (planned != null)
        ProfileInfoPill(
          icon: AppIcons.darkMode,
          label: planned % 60 == 0
              ? l10n.profileRhythmPlannedHours(planned ~/ 60)
              : l10n.profileRhythmPlannedHoursMinutes(
                  planned ~/ 60,
                  planned % 60,
                ),
        ),
      ProfileInfoPill(
        icon: AppIcons.calendar,
        label: rhythm.workDays.isEmpty
            ? l10n.profileRhythmNoWorkDays
            : rhythm.workDays.map((d) => labels[d]).join(', '),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSectionLabel(text: l10n.profileRhythmTitle),
        _BlockCard(
          subtitle: l10n.profileRhythmSubtitle,
          semanticsLabel: l10n.profileRhythmTitle,
          onTap: () => showLumenSheet<void>(
            context: context,
            builder: (_) => RhythmEditSheet(profile: profile),
          ),
          child: rhythm.isEmpty
              ? _EmptyPrompt(text: l10n.profileRhythmEmpty)
              : Wrap(spacing: 8, runSpacing: 8, children: pills),
        ),
      ],
    );
  }
}

class RhythmEditSheet extends ConsumerStatefulWidget {
  const RhythmEditSheet({super.key, required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<RhythmEditSheet> createState() => _RhythmEditSheetState();
}

class _RhythmEditSheetState extends ConsumerState<RhythmEditSheet> {
  late DailyRhythm _rhythm;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rhythm = widget.profile.rhythm;
  }

  Future<void> _pick({required bool wake}) async {
    final current = DailyRhythm.parseTime(
      wake ? _rhythm.wakeTime : _rhythm.sleepTime,
    );
    final picked = await showSystemTimePicker(
      context: context,
      initialTime: current == null
          ? TimeOfDay(hour: wake ? 7 : 23, minute: 0)
          : TimeOfDay(hour: current.$1, minute: current.$2),
    );
    if (picked == null || !mounted) return;
    final value = DailyRhythm.formatTime(picked.hour, picked.minute);
    setState(() {
      _rhythm = wake
          ? _rhythm.copyWith(wakeTime: value)
          : _rhythm.copyWith(sleepTime: value);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    try {
      await ref
          .read(userProfileProvider.notifier)
          .updateProfile(widget.profile.copyWith(rhythm: _rhythm));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _timeRow({
    required String label,
    required String? value,
    required bool wake,
  }) {
    final l10n = ref.watch(appLocalizationsProvider);
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        if (value != null)
          IconButton(
            tooltip: l10n.profileRhythmClear,
            icon: Icon(AppIcons.block, size: 18),
            onPressed: () => setState(() {
              _rhythm = wake
                  ? _rhythm.copyWith(clearWakeTime: true)
                  : _rhythm.copyWith(clearSleepTime: true);
            }),
          ),
        GlassActionChip(
          icon: AppIcons.edit,
          label: value == null
              ? l10n.profileRhythmPick
              : _timeText(context, value),
          onTap: () => _pick(wake: wake),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final labels = weekdayShortLabels(l10n);

    return GlassSheet(
      footer: FilledButton(
        onPressed: _saving ? null : _save,
        child: BusyButtonChild(
          busy: _saving,
          label: Text(l10n.profileEditSave),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.profileRhythmTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.profileRhythmSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.section),
          _timeRow(
            label: l10n.profileRhythmWake,
            value: _rhythm.wakeTime,
            wake: true,
          ),
          const SizedBox(height: 12),
          _timeRow(
            label: l10n.profileRhythmSleep,
            value: _rhythm.sleepTime,
            wake: false,
          ),
          const SizedBox(height: AppSpacing.section),
          Text(l10n.profileRhythmWorkDays, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final day in labels.entries)
                GlassChip(
                  label: day.value,
                  selected: _rhythm.workDays.contains(day.key),
                  onTap: () {
                    final next = Set<int>.from(_rhythm.workDays);
                    if (!next.remove(day.key)) next.add(day.key);
                    setState(
                      () => _rhythm = _rhythm.copyWith(workDays: next.toList()),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tempo com o Lumen (o menos relevante: fica no fim, discreto)

class ProfileUsageLine extends ConsumerWidget {
  const ProfileUsageLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usage = ref.watch(lumenUsageProvider).valueOrNull;
    if (usage == null) return const SizedBox.shrink();
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final since = DateFormat.yMMMM(l10n.localeName).format(usage.firstDay);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        l10n.profileUsageLine(since, usage.daysWithEntries),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      ),
    );
  }
}
