import Contacts
import ContactsUI
import Flutter
import UIKit

/// Seletor de contatos do iPhone (`CNContactPickerViewController`).
///
/// Roda fora do app e devolve só o contato tocado, então não pede acesso à
/// agenda. Contato com um telefone volta no primeiro toque; com vários, a
/// ficha abre e o toque no número escolhe. O pacote anterior declarava os
/// métodos do delegate numa subclasse sem `@objc`, e o iOS não os via: a
/// ficha abria, mas nenhum toque devolvia o número.
final class ContactPickerBridge: NSObject, CNContactPickerDelegate {
  static let channelName = "dev.prism.lumen/contact_picker"

  private static let shared = ContactPickerBridge()
  private var pending: FlutterResult?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "pickPhone":
        shared.present(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func present(result: @escaping FlutterResult) {
    if let previous = pending {
      previous(nil)
      pending = nil
    }
    guard let host = Self.topViewController() else {
      result(FlutterError(code: "no_host", message: nil, details: nil))
      return
    }
    pending = result
    let picker = CNContactPickerViewController()
    picker.delegate = self
    picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    picker.predicateForEnablingContact = NSPredicate(
      format: "phoneNumbers.@count > 0"
    )
    // Um número só: o toque no nome já escolhe. Vários: abre a ficha.
    picker.predicateForSelectionOfContact = NSPredicate(
      format: "phoneNumbers.@count == 1"
    )
    picker.predicateForSelectionOfProperty = NSPredicate(
      format: "key == 'phoneNumbers'"
    )
    host.present(picker, animated: true)
  }

  private func finish(_ value: Any?) {
    let result = pending
    pending = nil
    result?(value)
  }

  @objc func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    finish(nil)
  }

  @objc func contactPicker(
    _ picker: CNContactPickerViewController,
    didSelect contact: CNContact
  ) {
    let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
    finish(Self.payload(contact: contact, phone: phone))
  }

  @objc func contactPicker(
    _ picker: CNContactPickerViewController,
    didSelect contactProperty: CNContactProperty
  ) {
    let phone = (contactProperty.value as? CNPhoneNumber)?.stringValue ?? ""
    finish(Self.payload(contact: contactProperty.contact, phone: phone))
  }

  private static func payload(contact: CNContact, phone: String) -> [String: Any] {
    let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
    return ["name": name, "phone": phone]
  }

  /// A gaveta do Lumen fica apresentada por cima da raiz; o seletor abre
  /// sobre o que estiver no topo.
  private static func topViewController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
    var top = window?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
