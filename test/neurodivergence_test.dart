import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/profile/domain/care_context.dart';
import 'package:noa/features/profile/domain/neurodivergence.dart';
import 'package:noa/features/profile/domain/user_profile.dart';

void main() {
  group('Neurodivergência no CareContext', () {
    test('ida e volta pelo JSON guarda resposta e lista', () {
      const care = CareContext(
        neurodivergenceAnswer: NeurodivergenceAnswer.yes,
        neurodivergences: {Neurodivergence.autism, Neurodivergence.adhd},
        presentation: CarePresentation.combined,
      );
      final back = CareContext.fromMap(care.toMap());

      expect(back.neurodivergenceAnswer, NeurodivergenceAnswer.yes);
      expect(back.declaredNeurodivergences, {
        Neurodivergence.adhd,
        Neurodivergence.autism,
      });
      expect(back.visiblePresentation, CarePresentation.combined);
    });

    test('JSON antigo, sem o campo, lê sem resposta e mantém o tipo', () {
      final profile = UserProfile.fromMap({
        'id': 'p1',
        'careContext': {'status': 'diagnosed', 'presentation': 'inattentive'},
      });

      final care = profile.careContext;
      expect(care.neurodivergenceAnswer, isNull);
      expect(care.declaredNeurodivergences, isEmpty);
      expect(care.visiblePresentation, CarePresentation.inattentive);
    });

    test('"não" e "prefiro não dizer" não contam a lista marcada', () {
      for (final answer in [
        NeurodivergenceAnswer.no,
        NeurodivergenceAnswer.preferNotToSay,
      ]) {
        final care = CareContext(
          neurodivergenceAnswer: answer,
          neurodivergences: const {Neurodivergence.dyslexia},
        );
        expect(care.declaredNeurodivergences, isEmpty);
        expect(care.isEmpty, isFalse);
      }
    });

    test('"ainda não sei" abre a lista', () {
      const care = CareContext(
        neurodivergenceAnswer: NeurodivergenceAnswer.unsure,
        neurodivergences: {Neurodivergence.adhd},
      );
      expect(care.declaredNeurodivergences, {Neurodivergence.adhd});
    });

    test('tipo do TDAH some quando TDAH não está marcado', () {
      const care = CareContext(
        neurodivergenceAnswer: NeurodivergenceAnswer.yes,
        neurodivergences: {Neurodivergence.dyslexia},
        presentation: CarePresentation.hyperactive,
      );
      expect(care.visiblePresentation, isNull);
    });

    test('lista ignora valor desconhecido e repetido', () {
      final set = Neurodivergence.setFromList([
        'other',
        'adhd',
        'nao-existe',
        'adhd',
        3,
      ]);
      expect(set.toList(), [Neurodivergence.adhd, Neurodivergence.other]);
    });
  });
}
