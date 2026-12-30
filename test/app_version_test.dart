import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/settings/domain/app_version.dart';

void main() {
  test('AppVersion acompanha o version do pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);

    expect(match, isNotNull);
    expect(AppVersion.name, match!.group(1));
    expect(AppVersion.build, int.parse(match.group(2)!));
  });
}
