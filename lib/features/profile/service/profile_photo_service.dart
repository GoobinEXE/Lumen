import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// De onde vem a foto.
enum ProfilePhotoSource { gallery, camera }

/// Resultado de escolher uma foto.
enum ProfilePhotoFailure {
  /// A pessoa negou o acesso à câmera ou às fotos.
  accessDenied,

  /// O aparelho não tem câmera (simulador, tablet sem câmera).
  noCamera,

  /// Falha ao ler ou gravar o arquivo.
  failed,
}

class ProfilePhotoResult {
  const ProfilePhotoResult._({this.fileName, this.failure});

  const ProfilePhotoResult.saved(String fileName) : this._(fileName: fileName);
  const ProfilePhotoResult.cancelled() : this._();
  const ProfilePhotoResult.failed(ProfilePhotoFailure failure)
    : this._(failure: failure);

  final String? fileName;
  final ProfilePhotoFailure? failure;

  bool get isSaved => fileName != null;
  bool get isCancelled => fileName == null && failure == null;
}

/// Ponto de troca para testes: quem abre o seletor do sistema.
abstract class PhotoPicker {
  Future<String?> pick(ProfilePhotoSource source);

  /// Android: foto tirada enquanto o sistema fechou o app para liberar
  /// memória. Null quando não há nada pendente (e sempre no iOS).
  Future<String?> retrieveLost();
}

class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pick(ProfilePhotoSource source) async {
    final file = await _picker.pickImage(
      source: source == ProfilePhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      // Foto de avatar: pequena, leve e sem metadados de localização.
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.front,
      requestFullMetadata: false,
    );
    return file?.path;
  }

  @override
  Future<String?> retrieveLost() async {
    if (!Platform.isAndroid) return null;
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return null;
    return response.file?.path;
  }
}

/// Guarda a foto do perfil na pasta de documentos do app, só no aparelho.
class ProfilePhotoService {
  ProfilePhotoService({
    PhotoPicker? picker,
    Future<Directory> Function()? documentsDir,
  }) : _picker = picker ?? ImagePickerPhotoPicker(),
       _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  final PhotoPicker _picker;
  final Future<Directory> Function() _documentsDir;

  static const String folder = 'profile_photo';

  Future<Directory> _photoDir() async {
    final dir = Directory('${(await _documentsDir()).path}/$folder');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Caminho completo do arquivo salvo, ou null se ele não existe mais.
  Future<File?> resolve(String? fileName) async {
    if (fileName == null) return null;
    final file = File('${(await _photoDir()).path}/$fileName');
    return await file.exists() ? file : null;
  }

  /// Abre o seletor, copia a foto escolhida e apaga a anterior.
  Future<ProfilePhotoResult> pickAndStore(
    ProfilePhotoSource source, {
    String? previousFileName,
  }) async {
    final String? picked;
    try {
      picked = await _picker.pick(source);
    } on PlatformException catch (e) {
      return ProfilePhotoResult.failed(_failureFor(e));
    } catch (_) {
      return const ProfilePhotoResult.failed(ProfilePhotoFailure.failed);
    }
    if (picked == null) return const ProfilePhotoResult.cancelled();
    return _store(picked, previousFileName);
  }

  Future<ProfilePhotoResult> _store(
    String picked,
    String? previousFileName,
  ) async {
    try {
      final dir = await _photoDir();
      final ext = picked.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      final name = 'avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await File(picked).copy('${dir.path}/$name');
      if (previousFileName != null && previousFileName != name) {
        await remove(previousFileName);
      }
      return ProfilePhotoResult.saved(name);
    } catch (_) {
      return const ProfilePhotoResult.failed(ProfilePhotoFailure.failed);
    }
  }

  /// Recupera a foto que voltou depois de o Android fechar o app durante a
  /// câmera. Null quando não havia nada pendente.
  Future<ProfilePhotoResult?> recoverLost({String? previousFileName}) async {
    final String? path;
    try {
      path = await _picker.retrieveLost();
    } catch (_) {
      return null;
    }
    if (path == null) return null;
    return _store(path, previousFileName);
  }

  /// Apaga o arquivo; não falha se ele já não existe.
  Future<void> remove(String? fileName) async {
    final file = await resolve(fileName);
    if (file == null) return;
    try {
      await file.delete();
    } catch (_) {}
  }

  static ProfilePhotoFailure _failureFor(PlatformException e) {
    final code = e.code.toLowerCase();
    if (code.contains('camera_access_denied') ||
        code.contains('photo_access_denied') ||
        code.contains('denied')) {
      return ProfilePhotoFailure.accessDenied;
    }
    if (code.contains('no_available_camera') || code.contains('camera')) {
      return ProfilePhotoFailure.noCamera;
    }
    return ProfilePhotoFailure.failed;
  }
}
