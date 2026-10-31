import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../domain/care_contact.dart';
import 'care_contact_labels.dart';

/// Escolhe um contato para envio. Um contato volta direto, sem gaveta.
Future<CareContact?> pickCareContact(
  BuildContext context,
  AppLocalizations l10n,
  List<CareContact> contacts,
) async {
  if (contacts.isEmpty) return null;
  if (contacts.length == 1) return contacts.single;

  return showLumenSheet<CareContact>(
    context: context,
    builder: (context) => LumenKeyboardInset(
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final contact in contacts)
              ListTile(
                leading: const Icon(AppIcons.chat),
                title: Text(careContactDisplayName(l10n, contact)),
                subtitle: Text(
                  '${careContactRoleLabel(l10n, contact.role)} · '
                  '${contact.phone}',
                ),
                onTap: () => Navigator.pop(context, contact),
              ),
          ],
        ),
      ),
    ),
  );
}
