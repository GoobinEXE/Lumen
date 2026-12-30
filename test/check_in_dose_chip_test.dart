import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/medications/presentation/providers/medication_providers.dart';
import 'package:noa/features/routine_mood/presentation/check_in_form.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Etapa 1.5: o chip "Tomei medicação" segue as doses de hoje e avisa qual
/// dose o Salvar vai marcar.
void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));

  setUp(() => initializeDateFormatting('pt'));

  Future<GlobalKey<CheckInFormState>> pumpForm(
    WidgetTester tester, {
    required bool taken,
  }) async {
    final now = DateTime.now();
    final scheduled = DateTime(now.year, now.month, now.day, now.hour);
    final log = MedicationLog(
      id: 'dose-1',
      medicationId: 'm1',
      medicationName: 'Venvanse 30 mg',
      scheduledTime: scheduled,
      takenAt: taken ? scheduled : null,
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey<CheckInFormState>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          todayMedicationLogsProvider.overrideWith(
            (ref) => _FixedLogs(ref, [log]),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('pt', 'BR'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: SingleChildScrollView(
              child: CheckInForm(key: key, showHalo: false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return key;
  }

  testWidgets('ligar o chip avisa qual dose o Salvar vai marcar', (
    tester,
  ) async {
    final key = await pumpForm(tester, taken: false);
    expect(key.currentState!.draft().tookMedication, isFalse);
    expect(find.textContaining('Ao salvar'), findsNothing);

    await tester.ensureVisible(find.text(l10n.tookMedicationChip));
    await tester.tap(find.text(l10n.tookMedicationChip));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('de Venvanse 30 mg fica como tomada'),
      findsOneWidget,
    );
    final draft = key.currentState!.draft();
    expect(draft.tookMedication, isTrue);
    expect(draft.markDoseLogId, 'dose-1');

    key.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.draft().markDoseLogId, isNull);
    expect(find.textContaining('Ao salvar'), findsNothing);
  });

  testWidgets('dose tomada hoje deixa o chip ligado sem nada a marcar', (
    tester,
  ) async {
    final key = await pumpForm(tester, taken: true);

    final draft = key.currentState!.draft();
    expect(draft.tookMedication, isTrue);
    expect(draft.markDoseLogId, isNull);
    expect(find.textContaining('Ao salvar'), findsNothing);

    // Desligar vale só como resposta do Check-in; a dose segue tomada.
    await tester.ensureVisible(find.text(l10n.tookMedicationChip));
    await tester.tap(find.text(l10n.tookMedicationChip));
    await tester.pumpAndSettle();
    expect(key.currentState!.draft().tookMedication, isFalse);
  });
}

/// Doses de hoje fixas, sem repositório nem lembretes.
class _FixedLogs extends TodayMedicationLogsNotifier {
  _FixedLogs(Ref ref, this.logs)
    : super(
        ref.read(medicationRepositoryProvider),
        ref.read(medicationReminderServiceProvider),
        ref,
      );

  final List<MedicationLog> logs;

  @override
  Future<void> loadTodayLogs() async {
    state = AsyncValue.data(logs);
  }
}
