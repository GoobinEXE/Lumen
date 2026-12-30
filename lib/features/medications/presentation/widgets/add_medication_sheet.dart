import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';
import '../../../../integrations/healthkit_bridge/healthkit_bridge.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/localization/l10n_labels.dart';
import '../../../../core/localization/locale_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/glass_surface.dart';
import '../../../../core/theme/responsive.dart';
import '../../../../core/widgets/async_placeholders.dart';
import '../../../../core/providers.dart';
import '../../domain/medication.dart';
import '../../domain/medication_catalog.dart';
import '../../domain/medication_link.dart';
import '../providers/medication_providers.dart';
import 'catalog_info_panel.dart';
import 'health_medication_picker_sheet.dart';
import 'system_time_picker.dart';
import '../../../../core/widgets/glass_chip.dart';
import '../../../../core/widgets/glass_toast.dart';
import '../../../../core/widgets/reminder_level_picker.dart';
import '../../../../core/notifications/reminder_level.dart';
import '../../../profile/data/user_profile_repository.dart';
import '../../../profile/domain/daily_rhythm.dart';

class AddMedicationSheet extends ConsumerStatefulWidget {
  const AddMedicationSheet({super.key, this.existing});

  final Medication? existing;

  static Future<void> show(BuildContext context, {Medication? existing}) {
    return showLumenSheet<void>(
      context: context,
      builder: (context) => AddMedicationSheet(existing: existing),
    );
  }

  @override
  ConsumerState<AddMedicationSheet> createState() => _AddMedicationSheetState();
}

class _AddMedicationSheetState extends ConsumerState<AddMedicationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameFocus = FocusNode();
  final _dosageFocus = FocusNode();
  final _stockFocus = FocusNode();
  final _instructionsFocus = FocusNode();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _dosageController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  late final TextEditingController _instructionsController;

  List<TimeOfDay> _times = [const TimeOfDay(hour: 8, minute: 0)];
  int _durationHours = 12;

  /// Remédio do catálogo que o nome indica (ou o que a pessoa tocou).
  CatalogMedication? _catalog;

  /// A pessoa escolheu cadastrar como livre mesmo com o nome no catálogo.
  bool _forcedFree = false;

  /// Grupo do remédio livre.
  MedicationCategory? _category;
  int _keptTotalStock = 30;
  String _shapeIcon = 'capsule';
  ReminderLevel _reminderLevel = ReminderLevel.alarm;

  /// `null` até a pessoa mexer no interruptor: segue o nível do aviso.
  bool? _confirmDose;

  /// Minutos antes da hora de dormir do Perfil; `null` é horário fixo.
  int? _bedtimeOffset;
  bool _isSaving = false;

  /// Vínculo com o app Saúde; grava só no Salvar.
  String? _appleConceptId;
  String? _rxNormCode;
  String? _appleName;

  bool get _isEditing => widget.existing != null;

  void _onFieldFocus() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return;
    lumenEnsureSheetFieldVisible(focused);
  }

  @override
  void initState() {
    super.initState();
    for (final node in [
      _nameFocus,
      _dosageFocus,
      _stockFocus,
      _instructionsFocus,
    ]) {
      node.addListener(() {
        if (node.hasFocus) _onFieldFocus();
      });
    }
    final existing = widget.existing;
    if (existing == null) {
      // Dose e instrução vêm da receita: o app não preenche nenhuma das duas.
      _stockController.text = '28';
      _instructionsController = TextEditingController();
      return;
    }

    _nameController.text = existing.name;
    _dosageController.text = existing.dosage;
    _stockController.text = '${existing.remainingStock}';
    _durationHours = existing.effectDurationHours.clamp(1, 24);
    _catalog = existing.catalogEntry;
    _forcedFree =
        existing.catalogId == '' && matchCatalogByName(existing.name) != null;
    _category = existing.category;
    _keptTotalStock = existing.totalStock;
    _shapeIcon = existing.shapeIcon;
    _reminderLevel = existing.reminderLevel;
    _confirmDose = existing.confirmDose;
    _bedtimeOffset = existing.bedtimeOffsetMinutes;
    _appleConceptId = existing.appleConceptId;
    _rxNormCode = existing.rxNormCode;
    if (existing.isLinkedToAppleHealth) _resolveAppleName();
    _times = existing.scheduledTimes.map(_parseTime).toList();
    if (_times.isEmpty) {
      _times = [const TimeOfDay(hour: 8, minute: 0)];
    }
    _sortTimes();
    _instructionsController = TextEditingController(
      text: existing.instructions,
    );
  }

  /// O remédio guarda só o conceito; o nome vem da lista do app Saúde.
  Future<void> _resolveAppleName() async {
    final health = ref.read(healthServiceProvider);
    await health.initialize();
    if (!await health.isMedicationsApiAvailable()) return;
    final items = await health.readMedications();
    if (!mounted) return;
    for (final item in items) {
      if (item.appleConceptId != _appleConceptId) continue;
      setState(() => _appleName = _healthDisplayName(item));
      return;
    }
  }

  String _healthDisplayName(HealthKitMedicationInfo item) {
    final nickname = item.nickname?.trim() ?? '';
    return nickname.isNotEmpty ? nickname : item.name;
  }

  Future<void> _pickHealthMedication() async {
    HapticFeedback.selectionClick();
    final picked = await HealthMedicationPickerSheet.show(
      context,
      editingMedicationId: widget.existing?.id,
      selectedConceptId: _appleConceptId,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _appleConceptId = picked.appleConceptId;
      _rxNormCode = picked.rxNormCode;
      _appleName = _healthDisplayName(picked);
    });
  }

  void _unlinkHealthMedication() {
    HapticFeedback.selectionClick();
    setState(() {
      _appleConceptId = null;
      _rxNormCode = null;
      _appleName = null;
    });
  }

  MedicationSource _sourceForSave(Medication? existing) {
    final linked = _appleConceptId != null;
    if (existing == null) {
      return linked ? MedicationSource.linked : MedicationSource.local;
    }
    return sourceAfterLink(existing, linked: linked);
  }

  TimeOfDay _parseTime(String raw) {
    final parts = raw.split(':');
    final hour = int.tryParse(parts[0]) ?? 8;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void _sortTimes() {
    _times.sort(
      (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
    );
  }

  Future<void> _editTime(int index, AppLocalizations l10n) async {
    final picked = await showSystemTimePicker(
      context: context,
      initialTime: _times[index],
    );
    if (picked == null || !mounted) return;
    final formatted = _formatTime(picked);
    final isDuplicate = _times.asMap().entries.any(
      (entry) => entry.key != index && _formatTime(entry.value) == formatted,
    );
    if (isDuplicate) {
      showGlassToast(
        context,
        l10n.medDuplicateTimeWarning(picked.format(context)),
      );
      return;
    }
    setState(() {
      _times[index] = picked;
      _sortTimes();
    });
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _dosageFocus.dispose();
    _stockFocus.dispose();
    _instructionsFocus.dispose();
    _nameController.dispose();
    _dosageController.dispose();
    _stockController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  void _applyCatalog(CatalogMedication entry) {
    HapticFeedback.selectionClick();
    setState(() {
      _catalog = entry;
      _forcedFree = false;
      _nameController.text = entry.displayName;
      _shapeIcon = entry.shapeIcon;
      _durationHours = entry.defaultDurationHours ?? _durationHours;
      final instruction = entry.instruction;
      if (instruction != null) {
        _instructionsController.text = catalogInstructionText(
          ref.read(appLocalizationsProvider),
          instruction,
        );
      }
      _useNightTimeForSleep(entry);
    });
  }

  /// Remédio de dormir não pode nascer com alarme de manhã. Com hora de
  /// dormir no Perfil, o lembrete segue essa hora; sem ela, começa às 22:00
  /// se a pessoa ainda não mexeu no horário.
  void _useNightTimeForSleep(CatalogMedication? entry) {
    if (_isEditing || entry?.category != MedicationCategory.sleep) return;
    if (_sleepTime != null) {
      _bedtimeOffset ??= _defaultBedtimeOffset(entry);
      return;
    }
    const morning = TimeOfDay(hour: 8, minute: 0);
    if (_times.length == 1 && _times.single == morning) {
      _times = [const TimeOfDay(hour: 22, minute: 0)];
    }
  }

  /// Hora de dormir do Perfil › Seu ritmo.
  String? get _sleepTime {
    final value = ref.read(userProfileProvider).rhythm.sleepTime;
    return DailyRhythm.isValidTime(value) ? value : null;
  }

  bool get _isSleepMed {
    final category = _forcedFree
        ? _category
        : (_catalog?.category ?? _category);
    return category == MedicationCategory.sleep;
  }

  /// Ponto de partida pela bula: Circadin 1 a 2 h antes (EMA), zolpidem
  /// logo antes de deitar (FDA). Sem instrução da fonte, na hora de dormir.
  static int _defaultBedtimeOffset(CatalogMedication? entry) =>
      switch (entry?.instruction) {
        CatalogInstruction.afterFoodBeforeBed => 60,
        CatalogInstruction.rightBeforeBed => 0,
        null => 0,
      };

  /// O lembrete segue a hora de dormir: remédio de dormir, opção ligada e
  /// hora de dormir no Perfil.
  bool get _followsBedtime =>
      _isSleepMed && _bedtimeOffset != null && _sleepTime != null;

  /// O nome digitado decide se é do catálogo; a duração segue a bula até a
  /// pessoa mexer.
  void _onNameChanged(String value) {
    if (_forcedFree) {
      // Atualiza o filtro dos atalhos do catálogo.
      setState(() {});
      return;
    }
    final match = matchCatalogByName(value);
    setState(() {
      if (match?.id == _catalog?.id) return;
      _catalog = match;
      final hours = match?.defaultDurationHours;
      if (hours != null) _durationHours = hours;
      _useNightTimeForSleep(match);
    });
  }

  Future<void> _save(AppLocalizations l10n) async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      _nameFocus.requestFocus();
      return;
    }

    final sortedTimes = List<TimeOfDay>.from(_times)
      ..sort(
        (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
      );
    final seenTimes = <String>{};
    TimeOfDay? duplicateTime;
    for (final time in sortedTimes) {
      if (!seenTimes.add(_formatTime(time))) {
        duplicateTime = time;
        break;
      }
    }
    if (duplicateTime != null) {
      showGlassToast(
        context,
        l10n.medDuplicateTimeWarning(duplicateTime.format(context)),
      );
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isSaving = true);
    final name = _nameController.text.trim();
    final bedtimeTime = _followsBedtime
        ? bedtimeDoseTime(_sleepTime, _bedtimeOffset!)
        : null;
    final times = bedtimeTime != null
        ? [bedtimeTime]
        : sortedTimes.map(_formatTime).toList();
    final stock = int.tryParse(_stockController.text.trim()) ?? 30;
    final existing = widget.existing;
    final totalStock = existing == null
        ? stock
        : (stock > _keptTotalStock ? stock : _keptTotalStock);

    final saved = Medication(
      id: existing?.id ?? const Uuid().v4(),
      name: name,
      dosage: _dosageController.text.trim().isEmpty
          ? l10n.defaultDoseFallback
          : _dosageController.text.trim(),
      shapeIcon: _shapeIcon,
      scheduledTimes: times,
      totalStock: totalStock,
      remainingStock: stock,
      durationHours: _durationHours.clamp(1, 24),
      catalogId: _catalog?.id ?? '',
      category: _catalog == null ? _category : null,
      instructions: _instructionsController.text.trim(),
      active: existing?.active ?? true,
      daysOfWeek: existing?.daysOfWeek ?? const [1, 2, 3, 4, 5, 6, 7],
      refillWarningThreshold: existing?.refillWarningThreshold ?? 5,
      appleConceptId: _appleConceptId,
      rxNormCode: _rxNormCode,
      source: _sourceForSave(existing),
      reminderLevel: _reminderLevel,
      confirmDose: _confirmDose,
      bedtimeOffsetMinutes: bedtimeTime != null ? _bedtimeOffset : null,
    );

    try {
      await ref
          .read(todayMedicationLogsProvider.notifier)
          .saveMedication(saved);

      if (mounted) {
        Navigator.pop(context);
        final message = existing == null
            ? l10n.medRegisteredSuccess(name)
            : l10n.medUpdatedSuccess(name);
        showGlassToast(context, message);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final narrow = isNarrow(context);

    final fieldFill = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.04);

    final nameField = TextFormField(
      controller: _nameController,
      focusNode: _nameFocus,
      onChanged: _onNameChanged,
      scrollPadding: lumenSheetFieldScrollPadding,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return l10n.medNameRequiredError;
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: l10n.medNameLabel,
        hintText: l10n.medNameHint,
        filled: true,
        fillColor: fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
      ),
    );
    final dosageField = TextField(
      controller: _dosageController,
      focusNode: _dosageFocus,
      scrollPadding: lumenSheetFieldScrollPadding,
      decoration: InputDecoration(
        labelText: l10n.medDosageLabel,
        hintText: l10n.medDosageHint,
        filled: true,
        fillColor: fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
      ),
    );
    final timesEditor = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.medTimesSectionLabel,
          style: TextStyle(
            fontSize: kMinBodySecondary,
            fontWeight: FontWeight.w600,
            color: AppColors.mutedText(isDark),
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _times.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: l10n.medEditTimeTooltip(_times[i].format(context)),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      minimumSize: const Size(0, kMinTapTarget),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.input),
                      ),
                    ),
                    onPressed: () => _editTime(i, l10n),
                    icon: const Icon(Icons.alarm_rounded, size: 18),
                    label: Text(
                      l10n.medReminderLabel(_times[i].format(context)),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
              if (_times.length > 1)
                IconButton(
                  tooltip: l10n.medRemoveTimeTooltip(_times[i].format(context)),
                  onPressed: () => setState(() => _times.removeAt(i)),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              final last = _times.last;
              setState(() {
                _times = [
                  ..._times,
                  TimeOfDay(hour: (last.hour + 1) % 24, minute: last.minute),
                ];
                _sortTimes();
              });
            },
            icon: const Icon(AppIcons.add, size: 18),
            label: Text(l10n.medAddTimeButton),
          ),
        ),
      ],
    );
    final baseHours = _catalog?.defaultDurationHours;
    final catalogMatches = searchCatalog(_nameController.text);
    final durationEditor = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                baseHours == null
                    ? l10n.medDurationLabel
                    : '${l10n.medDurationLabel} · ${l10n.medDurationFromLabel(baseHours)}',
                style: TextStyle(
                  fontSize: kMinBodySecondary,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedText(isDark),
                ),
              ),
            ),
            if (baseHours != null && baseHours != _durationHours)
              TextButton(
                onPressed: () => setState(() => _durationHours = baseHours),
                child: Text(l10n.medDurationReset),
              ),
          ],
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            color: fieldFill,
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: _durationHours <= 1
                    ? null
                    : () => setState(() => _durationHours--),
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Text(
                  l10n.medWindowHours(_durationHours),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                onPressed: _durationHours >= 24
                    ? null
                    : () => setState(() => _durationHours++),
                icon: const Icon(AppIcons.add),
              ),
            ],
          ),
        ),
      ],
    );
    final healthAvailable =
        ref.watch(appleHealthMedsAvailableProvider).valueOrNull ?? false;
    final healthLinked = _appleConceptId != null;
    final healthLinkSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.medHealthLinkTitle,
          style: TextStyle(
            fontSize: kMinBodySecondary,
            fontWeight: FontWeight.w600,
            color: AppColors.mutedText(isDark),
          ),
        ),
        const SizedBox(height: 6),
        if (healthLinked) ...[
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _appleName == null
                      ? l10n.medHealthLinkLinkedGeneric
                      : l10n.medHealthLinkLinked(_appleName!),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, kMinTapTarget),
                ),
                onPressed: _pickHealthMedication,
                child: Text(l10n.medHealthLinkChange),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, kMinTapTarget),
                  foregroundColor: AppColors.mutedText(isDark),
                ),
                onPressed: _unlinkHealthMedication,
                child: Text(l10n.medHealthLinkRemove),
              ),
            ],
          ),
        ] else ...[
          Text(
            l10n.medHealthLinkNone,
            style: TextStyle(
              fontSize: kMinBodySecondary,
              height: 1.35,
              color: AppColors.mutedText(isDark),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              minimumSize: const Size(0, kMinTapTarget),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.input),
              ),
            ),
            onPressed: _pickHealthMedication,
            icon: const Icon(AppIcons.health, size: 18),
            label: Text(
              l10n.medHealthLinkChoose,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ],
    );
    final stockField = TextField(
      controller: _stockController,
      focusNode: _stockFocus,
      scrollPadding: lumenSheetFieldScrollPadding,
      keyboardType: TextInputType.number,
      // O teclado numérico do iPhone não tem tecla de fechar.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      decoration: InputDecoration(
        labelText: medicationStockFieldLabel(l10n, _shapeIcon),
        filled: true,
        fillColor: fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
      ),
    );

    return GlassSheet(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isEditing
                        ? l10n.editMedicationSheetTitle
                        : l10n.newMedicationSheetTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (catalogMatches.isNotEmpty) ...[
              Text(
                l10n.catalogSuggestionsLabel,
                style: TextStyle(
                  fontSize: kMinBodySecondary,
                  color: AppColors.mutedText(isDark),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                // Filtra pelo que a pessoa digita; com o nome vazio, mostra todos.
                children: [
                  for (final entry in catalogMatches)
                    GlassActionChip(
                      icon: AppIcons.forMedicationShape(entry.shapeIcon),
                      label: entry.displayName,
                      onTap: () => _applyCatalog(entry),
                    ),
                ],
              ),
            ],

            const SizedBox(height: AppSpacing.section),

            if (narrow) ...[
              nameField,
              const SizedBox(height: 12),
              dosageField,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: nameField),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: dosageField),
                ],
              ),

            const SizedBox(height: 12),
            CatalogInfoPanel(
              entry: _forcedFree ? null : _catalog,
              suggestion: _forcedFree
                  ? matchCatalogByName(_nameController.text)
                  : null,
              category: _category,
              onCategory: (value) => setState(() => _category = value),
              onUseFree: () => setState(() {
                _forcedFree = true;
                _catalog = null;
              }),
              onUseCatalog: (entry) => setState(() {
                _forcedFree = false;
                _catalog = entry;
                _durationHours = entry.defaultDurationHours ?? _durationHours;
              }),
            ),
            const SizedBox(height: AppSpacing.section),

            // Horários, janela e estoque um embaixo do outro: em duas
            // colunas os rótulos quebravam linha no iPhone.
            if (_isSleepMed) ...[
              _BedtimeFollowEditor(
                sleepTime: ref.watch(
                  userProfileProvider.select((p) => p.rhythm.sleepTime),
                ),
                offset: _bedtimeOffset,
                onChanged: (offset) {
                  HapticFeedback.selectionClick();
                  setState(() => _bedtimeOffset = offset);
                },
                defaultOffset: _defaultBedtimeOffset(_catalog),
              ),
              const SizedBox(height: 12),
            ],
            if (!_followsBedtime) timesEditor,
            if (_catalog?.defaultDurationHours != null) ...[
              const SizedBox(height: 16),
              durationEditor,
            ],
            const SizedBox(height: 16),
            stockField,

            const SizedBox(height: AppSpacing.section),

            ReminderLevelPicker(
              l10n: l10n,
              value: _reminderLevel,
              onChanged: (level) => setState(() => _reminderLevel = level),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              applyCupertinoTheme: true,
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.medConfirmDoseTitle),
              subtitle: Text(l10n.medConfirmDoseSubtitle),
              value: _confirmDose ?? _reminderLevel == ReminderLevel.alarm,
              onChanged: (value) {
                HapticFeedback.selectionClick();
                setState(() => _confirmDose = value);
              },
            ),

            if (healthAvailable) ...[
              const SizedBox(height: AppSpacing.section),
              healthLinkSection,
            ],

            const SizedBox(height: AppSpacing.section),

            TextField(
              controller: _instructionsController,
              focusNode: _instructionsFocus,
              scrollPadding: lumenSheetFieldScrollPadding,
              decoration: InputDecoration(
                labelText: l10n.medInstructionsLabel,
                hintText: l10n.medInstructionsHint,
                filled: true,
                fillColor: fieldFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.input),
                ),
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : () => _save(l10n),
                child: BusyButtonChild(
                  busy: _isSaving,
                  label: Text(l10n.saveMedicationButton),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Remédio de dormir: o lembrete pode seguir a hora de dormir do Perfil,
/// com quanto tempo antes tomar.
class _BedtimeFollowEditor extends ConsumerWidget {
  const _BedtimeFollowEditor({
    required this.sleepTime,
    required this.offset,
    required this.onChanged,
    required this.defaultOffset,
  });

  final String? sleepTime;
  final int? offset;
  final int defaultOffset;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final parsed = DailyRhythm.parseTime(sleepTime);
    String format(String hhmm) {
      final time = DailyRhythm.parseTime(hhmm)!;
      return MaterialLocalizations.of(
        context,
      ).formatTimeOfDay(TimeOfDay(hour: time.$1, minute: time.$2));
    }

    final on = parsed != null && offset != null;
    final doseTime = on ? bedtimeDoseTime(sleepTime, offset!) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          applyCupertinoTheme: true,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.medFollowBedtimeTitle),
          subtitle: Text(
            parsed == null
                ? l10n.medFollowBedtimeNeedsTime
                : l10n.medFollowBedtimeSubtitle(format(sleepTime!)),
          ),
          value: on,
          onChanged: parsed == null
              ? null
              : (value) => onChanged(value ? defaultOffset : null),
        ),
        if (on) ...[
          Text(
            l10n.medBedtimeOffsetLabel,
            style: TextStyle(
              fontSize: kMinBodySecondary,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final minutes in bedtimeOffsetChoices)
                GlassChip(
                  label: minutes == 0
                      ? l10n.medBedtimeAtBedtime
                      : minutes >= 60 && minutes % 60 == 0
                      ? l10n.hoursBeforeOption(minutes ~/ 60)
                      : l10n.minutesBeforeOption(minutes),
                  selected: offset == minutes,
                  onTap: () => onChanged(minutes),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.medBedtimeReminderAt(format(doseTime!)),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}
