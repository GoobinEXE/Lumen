import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/profile/domain/voice_tone_profile.dart';

void main() {
  test('a tela oferece só o registro da escrita, sem gênero', () {
    expect(VoiceToneProfile.selectable, [
      VoiceToneProfile.relaxed,
      VoiceToneProfile.casual,
      VoiceToneProfile.neutral,
      VoiceToneProfile.formal,
    ]);
  });

  test('tom antigo por gênero continua legível e vale como casual', () {
    for (final legacy in ['femaleAdult', 'girlYouth', 'boyYouth']) {
      final tone = VoiceToneProfile.fromMap(legacy);
      expect(tone.toMap(), legacy, reason: 'o JSON salvo não muda');
      expect(tone.register, VoiceToneProfile.casual);
    }
    expect(VoiceToneProfile.formal.register, VoiceToneProfile.formal);
  });
}
