import 'package:flutter_test/flutter_test.dart';
import 'package:noa/integrations/health/models/external_day_intake.dart';

void main() {
  test('soma água e atenção plena de outros apps e pula o Lumen', () {
    final intake = ExternalDayIntake.fromSamples(const [
      IntakeSample(
        kind: IntakeSampleKind.water,
        sourceId: lumenHealthSourceId,
        liters: 0.25,
      ),
      IntakeSample(
        kind: IntakeSampleKind.water,
        sourceId: 'com.waterllama',
        liters: 0.3,
      ),
      IntakeSample(
        kind: IntakeSampleKind.water,
        sourceId: 'com.apple.Health',
        liters: 0.2,
      ),
      IntakeSample(
        kind: IntakeSampleKind.mindfulness,
        sourceId: lumenHealthSourceId,
        minutes: 1,
      ),
      IntakeSample(
        kind: IntakeSampleKind.mindfulness,
        sourceId: 'com.calm',
        minutes: 10.4,
      ),
    ]);
    expect(intake.waterLiters, closeTo(0.5, 0.0001));
    expect(intake.mindfulMinutes, 10);
    expect(intake.isEmpty, isFalse);
  });

  test('só o Lumen ou nada lido: vazio, sem valor estimado', () {
    expect(ExternalDayIntake.fromSamples(const []).isEmpty, isTrue);
    expect(
      ExternalDayIntake.fromSamples(const [
        IntakeSample(
          kind: IntakeSampleKind.water,
          sourceId: lumenHealthSourceId,
          liters: 0.5,
        ),
      ]).isEmpty,
      isTrue,
    );
  });

  test('valor negativo ou zero não entra na soma', () {
    final intake = ExternalDayIntake.fromSamples(const [
      IntakeSample(kind: IntakeSampleKind.water, sourceId: 'x', liters: -1),
      IntakeSample(kind: IntakeSampleKind.mindfulness, sourceId: 'x'),
    ]);
    expect(intake.isEmpty, isTrue);
  });

  test('mapa volta igual', () {
    const intake = ExternalDayIntake(waterLiters: 0.75, mindfulMinutes: 12);
    final restored = ExternalDayIntake.fromMap(intake.toMap());
    expect(restored.waterLiters, 0.75);
    expect(restored.mindfulMinutes, 12);
    expect(ExternalDayIntake.fromMap(const {}).isEmpty, isTrue);
  });
}
