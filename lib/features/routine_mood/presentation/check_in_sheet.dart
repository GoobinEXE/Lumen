import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/async_placeholders.dart';
import 'check_in_form.dart';
import 'day_cards.dart';

/// Gaveta do Check-in, aberta pela carinha escolhida no Dia. É a única porta
/// do Check-in no app. Com [closingDay], é o check-in que fecha aquele dia,
/// aberto pela linha de fechamento do Dia ou pelo aviso de fechamento.
class CheckInSheet extends ConsumerStatefulWidget {
  const CheckInSheet({super.key, required this.valence, this.closingDay});

  final int valence;
  final DateTime? closingDay;

  /// Devolve `true` quando o Check-in foi salvo.
  static Future<bool?> show(
    BuildContext context, {
    required int valence,
    DateTime? closingDay,
  }) {
    return showLumenSheet<bool>(
      context: context,
      builder: (context) =>
          CheckInSheet(valence: valence, closingDay: closingDay),
    );
  }

  @override
  ConsumerState<CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends ConsumerState<CheckInSheet> {
  final GlobalKey<CheckInFormState> _formKey = GlobalKey<CheckInFormState>();
  bool _saving = false;

  Future<void> _save() async {
    final form = _formKey.currentState;
    if (_saving || form == null) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    final closingDay = widget.closingDay;
    if (closingDay == null) {
      await saveCheckIn(ref, form.draft());
    } else {
      await saveDayClosing(ref, form.draft(), day: closingDay);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final closingDay = widget.closingDay;
    final closing = closingDay != null;

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sheetTop,
        AppSpacing.screenH,
        0,
      ),
      // Fixo: humor marcado + Salvar são os 2 toques do Check-in.
      footer: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _saving ? null : _save,
          child: BusyButtonChild(
            busy: _saving,
            label: Text(
              closing ? l10n.dayClosingAction : l10n.checkInSaveButton,
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            closing ? l10n.dayClosingAction : l10n.checkinSectionTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          if (closingDay != null) ...[
            const SizedBox(height: 2),
            Text(
              _capitalize(
                DateFormat(
                  l10n.dateFormatFullPattern,
                  l10n.localeName,
                ).format(closingDay),
              ),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 16),
          CheckInForm(
            key: _formKey,
            initial: CheckInDraft(valence: widget.valence),
            showHalo: false,
            showFeelingHeader: false,
            closing: closing,
          ),
        ],
      ),
    );
  }
}

String _capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
