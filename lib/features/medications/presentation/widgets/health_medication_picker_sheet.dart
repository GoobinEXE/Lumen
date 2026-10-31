import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/localization/locale_provider.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/glass_surface.dart';
import '../../../../core/theme/responsive.dart';
import '../../../../core/widgets/async_placeholders.dart';
import '../../../../integrations/healthkit_bridge/healthkit_bridge.dart';
import '../../domain/medication_link.dart';
import '../providers/medication_providers.dart';

/// Remédios que a pessoa liberou para o Lumen no app Saúde. Devolve o escolhido
/// ou `null` quando a gaveta fecha sem escolha.
class HealthMedicationPickerSheet extends ConsumerStatefulWidget {
  const HealthMedicationPickerSheet({
    super.key,
    this.editingMedicationId,
    this.selectedConceptId,
  });

  /// Remédio aberto no editor; o conceito dele não conta como "já ligado".
  final String? editingMedicationId;
  final String? selectedConceptId;

  static Future<HealthKitMedicationInfo?> show(
    BuildContext context, {
    String? editingMedicationId,
    String? selectedConceptId,
  }) {
    return showLumenSheet<HealthKitMedicationInfo>(
      context: context,
      builder: (context) => HealthMedicationPickerSheet(
        editingMedicationId: editingMedicationId,
        selectedConceptId: selectedConceptId,
      ),
    );
  }

  @override
  ConsumerState<HealthMedicationPickerSheet> createState() =>
      _HealthMedicationPickerSheetState();
}

class _HealthMedicationPickerSheetState
    extends ConsumerState<HealthMedicationPickerSheet> {
  List<HealthKitMedicationInfo>? _items;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final health = ref.read(healthServiceProvider);
    await health.initialize();
    final items = await health.readMedications();
    if (!mounted) return;
    setState(() => _items = items.where((m) => m.isActive).toList());
  }

  /// Abre a folha do app Saúde para a pessoa escolher o que liberar e relê.
  Future<void> _requestAccess() async {
    if (_requesting) return;
    HapticFeedback.selectionClick();
    setState(() => _requesting = true);
    try {
      await ref.read(healthServiceProvider).requestMedicationsAccess();
      await _load();
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final medications =
        ref.watch(medicationsListProvider).valueOrNull ?? const [];
    final items = _items;

    final shareButton = TextButton.icon(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, kMinTapTarget),
      ),
      onPressed: _requesting ? null : _requestAccess,
      icon: const Icon(AppIcons.health, size: 18),
      label: BusyButtonChild(
        busy: _requesting,
        spinnerColor: AppColors.primary,
        spinnerSize: 16,
        label: Text(l10n.medHealthPickerShare),
      ),
    );

    return GlassSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.medHealthPickerTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (items.isEmpty) ...[
            Text(
              l10n.medHealthPickerEmpty,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.section),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(0, 52),
                ),
                onPressed: _requesting ? null : _requestAccess,
                icon: const Icon(AppIcons.health, size: 18),
                label: BusyButtonChild(
                  busy: _requesting,
                  label: Text(l10n.medHealthPickerShare),
                ),
              ),
            ),
          ] else ...[
            for (final item in items)
              _HealthMedicationRow(
                l10n: l10n,
                item: item,
                selected: item.appleConceptId == widget.selectedConceptId,
                usedBy: medicationUsingConcept(
                  medications,
                  item.appleConceptId,
                  exceptId: widget.editingMedicationId,
                )?.name,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.pop(context, item);
                },
              ),
            const SizedBox(height: 4),
            shareButton,
          ],
        ],
      ),
    );
  }
}

class _HealthMedicationRow extends StatelessWidget {
  const _HealthMedicationRow({
    required this.l10n,
    required this.item,
    required this.selected,
    required this.usedBy,
    required this.onTap,
  });

  final AppLocalizations l10n;
  final HealthKitMedicationInfo item;
  final bool selected;
  final String? usedBy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final nickname = item.nickname?.trim() ?? '';
    final title = nickname.isNotEmpty ? nickname : item.name;
    final subtitle = usedBy != null
        ? l10n.medHealthPickerInUse(usedBy!)
        : (nickname.isNotEmpty ? item.name : null);
    final enabled = usedBy == null;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        minVerticalPadding: 10,
        enabled: enabled,
        leading: Icon(
          AppIcons.medication,
          color: enabled ? AppColors.primary : muted,
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: TextStyle(fontSize: kMinBodySecondary, color: muted),
              ),
        trailing: selected
            ? const Icon(Icons.check_rounded, color: AppColors.primary)
            : null,
        onTap: enabled ? onTap : null,
      ),
    );
  }
}
