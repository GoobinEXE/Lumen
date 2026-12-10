import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../core/widgets/glass_chip.dart';
import '../../../core/widgets/reminder_level_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../medications/presentation/widgets/system_time_picker.dart';
import '../data/therapist_contact_repository.dart';
import '../domain/appointment_schedule.dart';
import '../domain/care_contact.dart';
import 'care_contact_labels.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../integrations/system/device_contact_picker.dart';

/// Sheet para criar ou editar um contato da rede de apoio.
class CareContactEditorSheet extends ConsumerStatefulWidget {
  const CareContactEditorSheet({super.key, this.existing});

  final CareContact? existing;

  static Future<void> show(BuildContext context, {CareContact? existing}) {
    return showLumenSheet<void>(
      context: context,
      builder: (context) => CareContactEditorSheet(existing: existing),
    );
  }

  @override
  ConsumerState<CareContactEditorSheet> createState() =>
      _CareContactEditorSheetState();
}

class _CareContactEditorSheetState
    extends ConsumerState<CareContactEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  late CareContactRole _role;
  DateTime? _nextAppointment;
  AppointmentRepeat _repeat = AppointmentRepeat.none;
  late AppointmentReminder _reminder;

  /// A pessoa mexeu nos avisos: trocar a repetição não volta ao padrão.
  bool _reminderTouched = false;

  /// Seletor de contatos aberto: um segundo toque não abre outro.
  bool _pickingContact = false;
  bool _saving = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    for (final node in [_nameFocus, _phoneFocus]) {
      node.addListener(() {
        if (!node.hasFocus) return;
        final ctx = node.context;
        if (ctx != null) lumenEnsureSheetFieldVisible(ctx);
      });
    }
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.displayName ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _role = existing?.role ?? CareContactRole.therapist;
    _nextAppointment = existing?.nextAppointment;
    _repeat = existing?.appointmentRepeat ?? AppointmentRepeat.none;
    _reminder =
        existing?.appointmentReminder ??
        AppointmentReminder.defaultsFor(_repeat);
    _reminderTouched = existing?.appointmentReminder != null;
  }

  /// Data mostrada no botão: na consulta fixa, a próxima da série.
  DateTime? get _shownAppointment {
    final anchor = _nextAppointment;
    if (anchor == null || !_repeat.recurring) return anchor;
    return nextAppointmentOccurrence(
          anchor: anchor,
          repeat: _repeat,
          now: DateTime.now(),
        ) ??
        anchor;
  }

  void _setRepeat(AppointmentRepeat repeat) {
    HapticFeedback.selectionClick();
    setState(() {
      // Sair da série guarda a próxima consulta dela como a avulsa.
      if (!repeat.recurring) _nextAppointment = _shownAppointment;
      _repeat = repeat;
      if (!_reminderTouched) {
        _reminder = AppointmentReminder.defaultsFor(repeat);
      }
    });
  }

  void _setReminder(AppointmentReminder reminder) {
    HapticFeedback.selectionClick();
    setState(() {
      _reminder = reminder;
      _reminderTouched = true;
    });
  }

  /// Data no seletor do sistema e depois a hora; cancelar qualquer um mantém
  /// o que estava.
  Future<void> _pickAppointment() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _shownAppointment;
    final date = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(today)
          ? current
          : today,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
    );
    if (date == null || !mounted) return;
    final time = await showSystemTimePicker(
      context: context,
      initialTime: current != null
          ? TimeOfDay.fromDateTime(current)
          : const TimeOfDay(hour: 9, minute: 0),
    );
    if (time == null || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _nextAppointment = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  /// Seletor de contatos do sistema: preenche nome (se vazio) e telefone.
  Future<void> _pickFromContacts(AppLocalizations l10n) async {
    if (_pickingContact) return;
    FocusScope.of(context).unfocus();
    _pickingContact = true;
    final PickedContact? picked;
    try {
      picked = await ref.read(deviceContactPickerProvider).pickPhone();
    } finally {
      _pickingContact = false;
    }
    if (!mounted) return;
    if (picked == null) return;
    final name = picked.name;
    final phone = normalizePickedPhone(
      picked.phone,
      defaultCallingCode: ref.read(deviceCallingCodeProvider),
    );
    if (phone.isEmpty) {
      showGlassToast(context, l10n.careContactPickNoPhone);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      if (name.isNotEmpty) _nameController.text = name;
      _phoneController.text = formatPhoneForDisplay(phone);
    });
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save(AppLocalizations l10n) async {
    if (_saving) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty && phone.isEmpty) {
      showGlassToast(context, l10n.careContactEmptyError);
      return;
    }
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    final existing = widget.existing;
    final contact = CareContact(
      id: existing?.id ?? const Uuid().v4(),
      role: _role,
      displayName: name.isEmpty ? null : name,
      phone: phone,
      updatedAt: DateTime.now(),
      nextAppointment: _nextAppointment,
      appointmentRepeat: _nextAppointment == null
          ? AppointmentRepeat.none
          : _repeat,
      appointmentReminder: _nextAppointment == null || !_reminderTouched
          ? null
          : _reminder,
    );
    await ref.read(careContactsProvider.notifier).upsert(contact);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _delete(AppLocalizations l10n) async {
    final existing = widget.existing;
    if (existing == null || _saving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.careContactDeleteConfirmTitle(
            careContactDisplayName(l10n, existing),
          ),
        ),
        content: Text(l10n.careContactDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelButton),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.careContactDeleteButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    await ref.read(careContactsProvider.notifier).delete(existing.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  InputDecoration _decoration(bool isDark, {String? hint}) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isDark
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.black.withValues(alpha: 0.04),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.input),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sheetTop,
        AppSpacing.screenH,
        AppSpacing.sheetBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _editing
                ? l10n.careContactEditorTitleEdit
                : l10n.careContactEditorTitleNew,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.careContactRoleLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          DropdownButtonFormField<CareContactRole>(
            initialValue: _role,
            decoration: _decoration(isDark),
            borderRadius: BorderRadius.circular(AppRadii.input),
            items: [
              for (final role in CareContactRole.values)
                DropdownMenuItem<CareContactRole>(
                  value: role,
                  child: Text(careContactRoleLabel(l10n, role)),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _role = value);
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                minimumSize: const Size(0, kMinTapTarget),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.input),
                ),
              ),
              onPressed: _saving ? null : () => _pickFromContacts(l10n),
              icon: const Icon(AppIcons.contacts, size: 18),
              label: Text(
                l10n.careContactPickFromContacts,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.careContactNameLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            focusNode: _nameFocus,
            scrollPadding: lumenSheetFieldScrollPadding,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: _decoration(isDark, hint: l10n.careContactNameHint),
          ),
          const SizedBox(height: 16),
          Text(l10n.careContactPhoneLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _phoneController,
            focusNode: _phoneFocus,
            scrollPadding: lumenSheetFieldScrollPadding,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: _decoration(isDark, hint: l10n.careContactPhoneHint),
            onSubmitted: (_) => _save(l10n),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.careContactAppointmentLabel,
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    minimumSize: const Size(0, kMinTapTarget),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                  ),
                  onPressed: _saving ? null : _pickAppointment,
                  icon: const Icon(AppIcons.calendar, size: 18),
                  label: Text(
                    _nextAppointment == null
                        ? l10n.careContactAppointmentPick
                        : careContactAppointmentText(l10n, _shownAppointment!),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              if (_nextAppointment != null)
                IconButton(
                  tooltip: l10n.careContactAppointmentClear,
                  constraints: const BoxConstraints(
                    minWidth: kMinTapTarget,
                    minHeight: kMinTapTarget,
                  ),
                  onPressed: _saving
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() => _nextAppointment = null);
                        },
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          if (_nextAppointment != null)
            _AppointmentReminderFields(
              l10n: l10n,
              repeat: _repeat,
              reminder: _reminder,
              enabled: !_saving,
              onRepeat: _setRepeat,
              onReminder: _setReminder,
            ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: _saving ? null : () => _save(l10n),
              child: Text(l10n.saveButton),
            ),
          ),
          if (_editing) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _saving ? null : () => _delete(l10n),
                child: Text(l10n.careContactDeleteButton),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Repetição e avisos da consulta, abaixo da data.
class _AppointmentReminderFields extends StatelessWidget {
  const _AppointmentReminderFields({
    required this.l10n,
    required this.repeat,
    required this.reminder,
    required this.enabled,
    required this.onRepeat,
    required this.onReminder,
  });

  final AppLocalizations l10n;
  final AppointmentRepeat repeat;
  final AppointmentReminder reminder;
  final bool enabled;
  final ValueChanged<AppointmentRepeat> onRepeat;
  final ValueChanged<AppointmentReminder> onReminder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(l10n.appointmentRepeatLabel, style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in AppointmentRepeat.values)
              GlassChip(
                label: appointmentRepeatLabel(l10n, value),
                selected: repeat == value,
                onTap: enabled ? () => onRepeat(value) : null,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.appointmentRemindersLabel, style: theme.textTheme.labelLarge),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.appointmentReminderDayBefore),
          subtitle: Text(
            l10n.appointmentReminderDayBeforeHint,
            style: TextStyle(color: muted),
          ),
          value: reminder.dayBefore,
          onChanged: enabled
              ? (value) => onReminder(reminder.copyWith(dayBefore: value))
              : null,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.appointmentReminderSameDayLabel,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GlassChip(
              label: l10n.appointmentReminderSameDayOff,
              selected: reminder.minutesBefore == 0,
              onTap: enabled
                  ? () => onReminder(reminder.copyWith(minutesBefore: 0))
                  : null,
            ),
            for (final minutes in appointmentLeadOptions)
              GlassChip(
                label: appointmentLeadLabel(l10n, minutes),
                selected: reminder.minutesBefore == minutes,
                onTap: enabled
                    ? () =>
                          onReminder(reminder.copyWith(minutesBefore: minutes))
                    : null,
              ),
          ],
        ),
        if (reminder.hasAnyAlert) ...[
          const SizedBox(height: 16),
          ReminderLevelPicker(
            l10n: l10n,
            value: reminder.level,
            onChanged: (ReminderLevel level) =>
                onReminder(reminder.copyWith(level: level)),
          ),
        ],
      ],
    );
  }
}
