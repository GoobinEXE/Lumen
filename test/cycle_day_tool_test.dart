import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/cycle/data/cycle_repository.dart';
import 'package:noa/features/cycle/domain/cycle.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('cycleDayMode', () {
    test('perfil feminino sem resposta vê a pergunta', () {
      expect(
        cycleDayMode(
          biologicalSex: 'female',
          enabled: false,
          promptAnswered: false,
        ),
        CycleDayMode.prompt,
      );
    });

    test('"agora não" esconde o bloco', () {
      expect(
        cycleDayMode(
          biologicalSex: 'female',
          enabled: false,
          promptAnswered: true,
        ),
        CycleDayMode.hidden,
      );
    });

    test('ciclo ligado aparece qualquer que seja o sexo informado', () {
      for (final sex in ['female', 'male', 'other', null]) {
        expect(
          cycleDayMode(biologicalSex: sex, enabled: true, promptAnswered: true),
          CycleDayMode.tracking,
        );
      }
    });

    test('masculino e outro não recebem a pergunta', () {
      for (final sex in ['male', 'other', null]) {
        expect(
          cycleDayMode(
            biologicalSex: sex,
            enabled: false,
            promptAnswered: false,
          ),
          CycleDayMode.hidden,
        );
      }
    });
  });

  test('Perfil oferece o ciclo a quem não marcou masculino', () {
    expect(
      cycleSectionOffered(biologicalSex: 'female', enabled: false),
      isTrue,
    );
    expect(cycleSectionOffered(biologicalSex: 'other', enabled: false), isTrue);
    expect(cycleSectionOffered(biologicalSex: 'male', enabled: false), isFalse);
    expect(cycleSectionOffered(biologicalSex: 'male', enabled: true), isTrue);
  });

  test('leitura vira mapa estável para export e assistente', () {
    final reading = cycleReadingOn([
      DateTime(2026, 11, 10),
    ], DateTime(2026, 12, 3));
    expect(reading!.toMap(), {
      'cycleDay': 24,
      'averageLength': 28,
      'phase': 'lateLuteal',
      'source': 'lumen_calendar_estimate',
    });
  });

  test('responder a pergunta fica salvo, sim ou agora não', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = CycleRepository(prefs);
    expect(repo.promptAnswered, isFalse);
    await repo.dismissPrompt();
    expect(repo.promptAnswered, isTrue);
    expect(repo.enabled, isFalse);

    SharedPreferences.setMockInitialValues({});
    final fresh = CycleRepository(await SharedPreferences.getInstance());
    await fresh.setEnabled(true);
    expect(fresh.enabled, isTrue);
    expect(fresh.promptAnswered, isTrue);
  });
}
