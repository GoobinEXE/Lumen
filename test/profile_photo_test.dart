import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/profile/domain/user_profile.dart';
import 'package:noa/features/profile/service/profile_photo_service.dart';

class _FakePicker implements PhotoPicker {
  _FakePicker(this.result);

  /// Caminho devolvido, `null` = cancelou, exceção = falha do sistema.
  Object? result;
  ProfilePhotoSource? lastSource;

  /// Foto devolvida pelo Android depois de fechar o app.
  String? lost;

  @override
  Future<String?> retrieveLost() async => lost;

  @override
  Future<String?> pick(ProfilePhotoSource source) async {
    lastSource = source;
    final value = result;
    if (value is Exception) throw value;
    return value as String?;
  }
}

void main() {
  late Directory root;
  late Directory docs;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('lumen_photo_test');
    docs = Directory('${root.path}/docs')..createSync();
  });

  tearDown(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  Future<String> sourceImage(String name) async {
    final file = File('${root.path}/$name');
    await file.writeAsBytes([1, 2, 3, 4]);
    return file.path;
  }

  ProfilePhotoService service(_FakePicker picker) =>
      ProfilePhotoService(picker: picker, documentsDir: () async => docs);

  group('UserProfile.photoFileName', () {
    test('perfil antigo abre sem foto', () {
      expect(UserProfile.fromMap({'id': 'a'}).photoFileName, isNull);
    });

    test('ida e volta pelo JSON e limpar', () {
      final p = UserProfile(
        id: 'a',
        updatedAt: DateTime(2026, 11, 12),
        photoFileName: 'avatar_1.jpg',
      );
      final back = UserProfile.fromMap(p.toMap());
      expect(back.photoFileName, 'avatar_1.jpg');
      expect(back.copyWith(clearPhoto: true).photoFileName, isNull);
    });

    test('caminho com pasta ou ".." não é aceito', () {
      for (final bad in ['../x.jpg', 'a/b.jpg', r'a\b.jpg', '', '  ']) {
        expect(
          UserProfile.fromMap({'id': 'a', 'photoFileName': bad}).photoFileName,
          isNull,
          reason: bad,
        );
      }
    });
  });

  group('ProfilePhotoService', () {
    test('salva a foto escolhida na pasta do app e acha de novo', () async {
      final picker = _FakePicker(await sourceImage('picked.jpg'));
      final result = await service(
        picker,
      ).pickAndStore(ProfilePhotoSource.gallery);

      expect(result.isSaved, isTrue);
      expect(result.fileName, startsWith('avatar_'));
      final file = await service(picker).resolve(result.fileName);
      expect(file, isNotNull);
      expect(file!.path, startsWith('${docs.path}/profile_photo/'));
      expect(await file.readAsBytes(), [1, 2, 3, 4]);
    });

    test('trocar a foto apaga a anterior', () async {
      final picker = _FakePicker(await sourceImage('a.jpg'));
      final svc = service(picker);
      final first = await svc.pickAndStore(ProfilePhotoSource.gallery);
      await Future<void>.delayed(const Duration(milliseconds: 2));
      picker.result = await sourceImage('b.png');
      final second = await svc.pickAndStore(
        ProfilePhotoSource.camera,
        previousFileName: first.fileName,
      );

      expect(second.fileName, endsWith('.png'));
      expect(picker.lastSource, ProfilePhotoSource.camera);
      expect(await svc.resolve(first.fileName), isNull);
      expect(await svc.resolve(second.fileName), isNotNull);
    });

    test('cancelar não grava nada', () async {
      final result = await service(
        _FakePicker(null),
      ).pickAndStore(ProfilePhotoSource.gallery);
      expect(result.isCancelled, isTrue);
    });

    test('acesso negado e sem câmera viram falhas próprias', () async {
      final denied = await service(
        _FakePicker(PlatformException(code: 'camera_access_denied')),
      ).pickAndStore(ProfilePhotoSource.camera);
      expect(denied.failure, ProfilePhotoFailure.accessDenied);

      final noCamera = await service(
        _FakePicker(PlatformException(code: 'no_available_camera')),
      ).pickAndStore(ProfilePhotoSource.camera);
      expect(noCamera.failure, ProfilePhotoFailure.noCamera);

      final other = await service(
        _FakePicker(PlatformException(code: 'invalid_image')),
      ).pickAndStore(ProfilePhotoSource.gallery);
      expect(other.failure, ProfilePhotoFailure.failed);
    });

    test('arquivo que sumiu resolve como sem foto', () async {
      expect(
        await service(_FakePicker(null)).resolve('nao_existe.jpg'),
        isNull,
      );
      expect(await service(_FakePicker(null)).resolve(null), isNull);
    });

    test('remover apaga e não falha se já não existe', () async {
      final picker = _FakePicker(await sourceImage('c.jpg'));
      final svc = service(picker);
      final saved = await svc.pickAndStore(ProfilePhotoSource.gallery);
      await svc.remove(saved.fileName);
      expect(await svc.resolve(saved.fileName), isNull);
      await svc.remove(saved.fileName);
    });
  });

  group('recuperação no Android', () {
    test(
      'foto devolvida depois de o app fechar vira a foto do perfil',
      () async {
        final picker = _FakePicker(null)..lost = await sourceImage('lost.jpg');
        final result = await service(picker).recoverLost();
        expect(result?.isSaved, isTrue);
        expect(await service(picker).resolve(result!.fileName), isNotNull);
      },
    );

    test('sem nada pendente, não faz nada', () async {
      expect(await service(_FakePicker(null)).recoverLost(), isNull);
    });
  });
}
