import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/app/shell_notification_router.dart';

void main() {
  late ValueNotifier<int> meds;
  late ValueNotifier<int> routine;
  late DateTime now;
  late int medsOpens;
  late int routineOpens;
  late ShellNotificationRouter router;

  ShellNotificationRouter build() => ShellNotificationRouter(
    medications: meds,
    routine: routine,
    onOpenMedications: () => medsOpens++,
    onOpenRoutine: () => routineOpens++,
    clock: () => now,
  );

  setUp(() {
    meds = ValueNotifier<int>(0);
    routine = ValueNotifier<int>(0);
    now = DateTime(2026, 11, 13, 9);
    medsOpens = 0;
    routineOpens = 0;
    router = build();
  });

  tearDown(() {
    router.dispose();
    meds.dispose();
    routine.dispose();
  });

  test('sem toque antes do shell, nada fica pendente', () {
    final pending = router.start();
    expect(pending.medications, isFalse);
    expect(pending.routine, isFalse);
    expect(medsOpens, 0);
    expect(routineOpens, 0);
  });

  test('toque que chegou antes do shell volta como pendente', () {
    meds.value = 1;
    routine.value = 2;
    router = build();
    final pending = router.start();
    expect(pending.medications, isTrue);
    expect(pending.routine, isTrue);
    // O shell decide quando abrir; o start não abre nada sozinho.
    expect(medsOpens, 0);
    expect(routineOpens, 0);
  });

  test('toque novo no remédio abre Remédios, o de tarefa abre o Dia', () {
    router.start();
    meds.value++;
    expect(medsOpens, 1);
    expect(routineOpens, 0);

    now = now.add(const Duration(seconds: 5));
    routine.value++;
    expect(routineOpens, 1);
    expect(medsOpens, 1);
  });

  test('toques repetidos em menos de 2 s abrem a aba uma vez', () {
    router.start();
    meds.value++;
    now = now.add(const Duration(milliseconds: 1500));
    meds.value++;
    expect(medsOpens, 1);

    now = now.add(const Duration(seconds: 1));
    meds.value++;
    expect(medsOpens, 2);
  });

  test('o intervalo de cada bus é separado', () {
    router.start();
    meds.value++;
    routine.value++;
    expect(medsOpens, 1);
    expect(routineOpens, 1);
  });

  test('pendente atendido no 1º frame segura o toque repetido logo depois', () {
    meds.value = 1;
    router = build();
    final pending = router.start();
    if (pending.medications) router.openMedications();
    meds.value++;
    expect(medsOpens, 1);
  });

  test('depois do dispose o bus não abre mais nada', () {
    router.start();
    router.dispose();
    meds.value++;
    routine.value++;
    expect(medsOpens, 0);
    expect(routineOpens, 0);
  });

  test('aviso de consulta abre a Pasta clínica, também no app fechado', () {
    final clinical = ValueNotifier<int>(1);
    var clinicalOpens = 0;
    final withClinical = ShellNotificationRouter(
      medications: meds,
      routine: routine,
      clinical: clinical,
      onOpenMedications: () => medsOpens++,
      onOpenRoutine: () => routineOpens++,
      onOpenClinical: () => clinicalOpens++,
      clock: () => now,
    );
    final pending = withClinical.start();
    expect(pending.clinical, isTrue);
    withClinical.openClinical();
    expect(clinicalOpens, 1);

    now = now.add(const Duration(seconds: 5));
    clinical.value++;
    expect(clinicalOpens, 2);
    expect(routineOpens, 0);
    withClinical.dispose();
    clinical.dispose();
  });
}
