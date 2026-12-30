import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/medications/presentation/widgets/medication_card.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O card diz que o lembrete de hoje saiu quando a dose é marcada antes da
/// hora.
void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));

  setUp(() => initializeDateFormatting('pt'));

  Future<void> pump(
    WidgetTester tester, {
    required DateTime scheduled,
    bool taken = false,
    bool skipped = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appLocalizationsProvider.overrideWithValue(l10n),
        ],
        child: MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MedicationCard(
                medication: Medication(
                  id: 'm',
                  name: 'Remédio',
                  dosage: '3 mg',
                  scheduledTimes: const ['22:00'],
                  remainingStock: 20,
                ),
                log: MedicationLog(
                  id: 'l',
                  medicationId: 'm',
                  medicationName: 'Remédio 3 mg',
                  scheduledTime: scheduled,
                  takenAt: taken ? DateTime.now() : null,
                  skipped: skipped,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder note(DateTime at) => find.text(
    l10n.medReminderCanceledForDose(DateFormat.Hm('pt').format(at)),
  );

  testWidgets('só aparece na dose resolvida antes da hora', (tester) async {
    final ahead = DateTime.now().add(const Duration(hours: 2));
    final past = DateTime.now().subtract(const Duration(hours: 2));

    await pump(tester, scheduled: ahead);
    expect(note(ahead), findsNothing);
    await pump(tester, scheduled: ahead, taken: true);
    expect(note(ahead), findsOneWidget);
    await pump(tester, scheduled: ahead, skipped: true);
    expect(note(ahead), findsOneWidget);
    await pump(tester, scheduled: past, taken: true);
    expect(note(past), findsNothing);
  });
}
