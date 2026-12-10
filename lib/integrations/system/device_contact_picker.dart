import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';

/// Contato escolhido no seletor do sistema: só o nome e o número tocados.
class PickedContact {
  const PickedContact({required this.name, required this.phone});

  final String name;
  final String phone;
}

/// Seletor de contatos do aparelho (`CNContactPickerViewController` no iOS,
/// `ACTION_PICK` no Android). Roda fora do app e devolve só o número tocado,
/// então não pede acesso à agenda. A UI chama só esta API.
///
/// No iPhone o seletor vem da ponte do Runner (`ContactPickerBridge.swift`):
/// o do pacote abria a ficha e não devolvia o número tocado.
class DeviceContactPicker {
  DeviceContactPicker({
    FlutterNativeContactPicker? picker,
    MethodChannel? iosChannel,
    bool? useIosBridge,
  }) : _picker = picker ?? FlutterNativeContactPicker(),
       _iosChannel = iosChannel ?? const MethodChannel(_iosChannelName),
       _useIosBridge =
           useIosBridge ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  static const String _iosChannelName = 'dev.prism.lumen/contact_picker';

  final FlutterNativeContactPicker _picker;
  final MethodChannel _iosChannel;
  final bool _useIosBridge;

  /// `null` quando a pessoa cancela ou o contato não tem telefone.
  Future<PickedContact?> pickPhone() async {
    try {
      return _useIosBridge ? await _pickOnIos() : await _pickWithPlugin();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<PickedContact?> _pickOnIos() async {
    final raw = await _iosChannel.invokeMapMethod<String, Object?>('pickPhone');
    if (raw == null) return null;
    return pickedContactFrom(
      name: raw['name'] as String?,
      phone: raw['phone'] as String?,
    );
  }

  Future<PickedContact?> _pickWithPlugin() async {
    final contact = await _picker.selectPhoneNumber();
    if (contact == null) return null;
    return pickedContactFrom(
      name: contact.fullName,
      phone:
          contact.selectedPhoneNumber ??
          (contact.phoneNumbers?.isNotEmpty == true
              ? contact.phoneNumbers!.first
              : null),
    );
  }
}

/// Contato com telefone, ou `null` quando o número veio vazio.
@visibleForTesting
PickedContact? pickedContactFrom({String? name, String? phone}) {
  final number = (phone ?? '').trim();
  if (number.isEmpty) return null;
  return PickedContact(name: (name ?? '').trim(), phone: number);
}
