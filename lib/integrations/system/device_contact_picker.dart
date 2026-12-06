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
class DeviceContactPicker {
  DeviceContactPicker({FlutterNativeContactPicker? picker})
    : _picker = picker ?? FlutterNativeContactPicker();

  final FlutterNativeContactPicker _picker;

  /// `null` quando a pessoa cancela ou o contato não tem telefone.
  Future<PickedContact?> pickPhone() async {
    try {
      final contact = await _picker.selectPhoneNumber();
      if (contact == null) return null;
      final phone =
          (contact.selectedPhoneNumber ??
                  (contact.phoneNumbers?.isNotEmpty == true
                      ? contact.phoneNumbers!.first
                      : ''))
              .trim();
      if (phone.isEmpty) return null;
      return PickedContact(name: (contact.fullName ?? '').trim(), phone: phone);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
