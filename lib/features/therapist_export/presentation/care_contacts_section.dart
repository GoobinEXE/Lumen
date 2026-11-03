import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_toast.dart';
import '../data/therapist_contact_repository.dart';
import '../domain/care_contact.dart';
import '../service/whatsapp_text_formatter.dart';
import 'care_contact_editor_sheet.dart';
import 'care_contact_labels.dart';

/// Meus profissionais: lugar canônico para cadastrar, editar, ligar e abrir o
/// WhatsApp de quem acompanha a pessoa. Quem tem a próxima consulta vem
/// primeiro.
class CareContactsSection extends ConsumerWidget {
  const CareContactsSection({super.key});

  Future<void> _call(
    BuildContext context,
    AppLocalizations l10n,
    CareContact contact,
  ) async {
    final number = contact.phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (number.isEmpty) return;
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (_) {}
    if (!opened && context.mounted) _showLaunchFailed(context, l10n);
  }

  Future<void> _whatsApp(
    BuildContext context,
    AppLocalizations l10n,
    CareContact contact,
  ) async {
    var opened = false;
    try {
      opened = await WhatsappTextFormatter.sendToWhatsApp(
        messageText: '',
        phoneNumber: contact.phone,
      );
    } catch (_) {}
    if (!opened && context.mounted) _showLaunchFailed(context, l10n);
  }

  void _showLaunchFailed(BuildContext context, AppLocalizations l10n) {
    showGlassToast(context, l10n.careContactLaunchFailed);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final contactsAsync = ref.watch(careContactsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.careContactsSectionTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                l10n.careContactsSectionHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: muted,
                  fontSize: kMinBodySecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        GlassSurface(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: 8,
          ),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                contactsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: SlotSkeleton(height: 56, bars: 2),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(l10n.errorLoading('$err')),
                  ),
                  data: (saved) {
                    if (saved.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l10n.careContactsEmpty,
                          style: theme.textTheme.bodyMedium,
                        ),
                      );
                    }
                    final contacts = contactsByNextAppointment(
                      saved,
                      DateTime.now(),
                    );
                    return Column(
                      children: [
                        for (final contact in contacts)
                          _ContactRow(
                            contact: contact,
                            l10n: l10n,
                            onEdit: () => CareContactEditorSheet.show(
                              context,
                              existing: contact,
                            ),
                            onCall: () => _call(context, l10n, contact),
                            onWhatsApp: () => _whatsApp(context, l10n, contact),
                          ),
                      ],
                    );
                  },
                ),
                TextButton.icon(
                  onPressed: () => CareContactEditorSheet.show(context),
                  icon: const Icon(AppIcons.add, size: 20),
                  label: Text(l10n.careContactAdd),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.contact,
    required this.l10n,
    required this.onEdit,
    required this.onCall,
    required this.onWhatsApp,
  });

  final CareContact contact;
  final AppLocalizations l10n;
  final VoidCallback onEdit;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final hasPhone = contact.phone.trim().isNotEmpty;
    final name = careContactDisplayName(l10n, contact);
    final role = careContactRoleLabel(l10n, contact.role);
    final hasName = (contact.displayName?.trim() ?? '').isNotEmpty;
    final appointment = contact.hasUpcomingAppointment(DateTime.now())
        ? l10n.careContactAppointmentShort(
            careContactAppointmentText(l10n, contact.nextAppointment!),
          )
        : null;

    return Semantics(
      container: true,
      label: appointment == null
          ? '$role, $name'
          : '$role, $name, $appointment',
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(AppRadii.input),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (hasName) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                            ),
                            child: Text(
                              role,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: isDark
                                    ? AppColors.primaryLight
                                    : AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasPhone
                          ? contact.phone.trim()
                          : l10n.careContactPhoneEmpty,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: muted,
                        fontSize: kMinBodySecondary,
                      ),
                    ),
                    if (appointment != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            AppIcons.calendar,
                            size: 13,
                            color: isDark
                                ? AppColors.primaryLight
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              appointment,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: kMinBodySecondary,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.primaryLight
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (hasPhone) ...[
                IconButton(
                  tooltip: l10n.careContactWhatsAppTooltip,
                  icon: const Icon(AppIcons.chat, size: 20),
                  color: AppColors.primary,
                  onPressed: onWhatsApp,
                ),
                IconButton(
                  tooltip: l10n.careContactCallTooltip,
                  icon: const Icon(Icons.call_outlined, size: 20),
                  color: AppColors.primary,
                  onPressed: onCall,
                ),
              ] else
                IconButton(
                  tooltip: l10n.careContactEditTooltip,
                  icon: Icon(AppIcons.edit, size: 20, color: muted),
                  onPressed: onEdit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
