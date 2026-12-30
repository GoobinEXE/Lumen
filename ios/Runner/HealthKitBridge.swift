import Flutter
import HealthKit
import UIKit

/// Ponte MethodChannel para tipos HealthKit fora do plugin `health`.
final class HealthKitBridge: NSObject {
  static let channelName = "dev.prism.lumen/healthkit_bridge"
  private let store = HKHealthStore()

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    let instance = HealthKitBridge()
    channel.setMethodCallHandler { call, result in
      instance.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestAuthorization":
      requestAuthorization(result: result)
    case "writeStateOfMind":
      writeStateOfMind(args: call.arguments as? [String: Any], result: result)
    case "readStateOfMind":
      readStateOfMind(args: call.arguments as? [String: Any], result: result)
    case "readTimeInDaylight":
      if #available(iOS 17.0, *) {
        readQuantityDaily(
          identifier: .timeInDaylight,
          unit: HKUnit.minute(),
          cumulative: true,
          args: call.arguments as? [String: Any],
          result: result
        )
      } else {
        result([:])
      }
    case "readEnvironmentalAudio":
      readQuantityDaily(
        identifier: .environmentalAudioExposure,
        unit: HKUnit.decibelAWeightedSoundPressureLevel(),
        cumulative: false,
        args: call.arguments as? [String: Any],
        result: result
      )
    case "readHeadphoneAudio":
      readQuantityDaily(
        identifier: .headphoneAudioExposure,
        unit: HKUnit.decibelAWeightedSoundPressureLevel(),
        cumulative: false,
        args: call.arguments as? [String: Any],
        result: result
      )
    case "readMedications":
      readMedications(result: result)
    case "readDoseEvents":
      readDoseEvents(args: call.arguments as? [String: Any], result: result)
    case "requestMedicationsAccess":
      requestMedicationsAccess(result: result)
    case "isMedicationsApiAvailable":
      result(medicationsApiAvailable())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Auth

  /// Um pedido só, com todos os tipos do Lumen. Antes o plugin `health` pedia
  /// os dele e a ponte pedia os extras logo em seguida; numa instalação nova a
  /// segunda folha do Saúde não respondia e o botão Conectar girava sem fim.
  /// Os tipos do plugin espelham `plugin_health_store.dart`.
  private func requestAuthorization(result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable() else {
      result(false)
      return
    }

    var readTypes = Set<HKObjectType>()
    var shareTypes = Set<HKSampleType>()

    let quantityReads: [HKQuantityTypeIdentifier] = [
      .heartRate,
      .heartRateVariabilitySDNN,
      .restingHeartRate,
      .stepCount,
      .appleExerciseTime,
      .height,
      .bodyMass,
      .environmentalAudioExposure,
      .headphoneAudioExposure,
    ]
    for identifier in quantityReads {
      if let type = HKQuantityType.quantityType(forIdentifier: identifier) {
        readTypes.insert(type)
      }
    }
    if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
      readTypes.insert(sleep)
    }
    for identifier in [HKCharacteristicTypeIdentifier.biologicalSex, .dateOfBirth] {
      if let type = HKCharacteristicType.characteristicType(forIdentifier: identifier) {
        readTypes.insert(type)
      }
    }
    if let water = HKQuantityType.quantityType(forIdentifier: .dietaryWater) {
      readTypes.insert(water)
      shareTypes.insert(water)
    }
    if let mindful = HKCategoryType.categoryType(forIdentifier: .mindfulSession) {
      readTypes.insert(mindful)
      shareTypes.insert(mindful)
    }
    if #available(iOS 17.0, *) {
      if let daylight = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) {
        readTypes.insert(daylight)
      }
    }
    if #available(iOS 18.0, *) {
      let som = HKObjectType.stateOfMindType()
      readTypes.insert(som)
      if let sampleType = som as? HKSampleType {
        shareTypes.insert(sampleType)
      }
    }

    store.requestAuthorization(toShare: shareTypes, read: readTypes) { success, error in
      if let error {
        NSLog("[HealthKitBridge] auth error: \(error.localizedDescription)")
      }
      Self.reply(result, success)
    }
  }

  /// O HealthKit chama os callbacks numa fila de fundo; a resposta do canal
  /// precisa sair na thread principal.
  private static func reply(_ result: @escaping FlutterResult, _ value: Any?) {
    DispatchQueue.main.async {
      result(value)
    }
  }

  // MARK: - Medications

  /// Sistema de codificação do RxNorm em `HKClinicalCoding`.
  private static let rxNormSystem = "http://www.nlm.nih.gov/research/umls/rxnorm"

  private func medicationsApiAvailable() -> Bool {
    if #available(iOS 26.0, *) {
      return HKHealthStore.isHealthDataAvailable()
    }
    return false
  }

  /// Folha do app Saúde em que a pessoa escolhe quais remédios o Lumen lê.
  /// O iOS mostra a folha a cada chamada, então só roda por toque da pessoa,
  /// nunca colada ao pedido geral do Conectar.
  private func requestMedicationsAccess(result: @escaping FlutterResult) {
    guard #available(iOS 26.0, *), HKHealthStore.isHealthDataAvailable() else {
      result(false)
      return
    }
    store.requestPerObjectReadAuthorization(
      for: HKObjectType.userAnnotatedMedicationType(),
      predicate: nil
    ) { success, error in
      if let error {
        NSLog("[HealthKitBridge] requestMedicationsAccess: \(error.localizedDescription)")
      }
      Self.reply(result, success)
    }
  }

  /// Remédios que a pessoa liberou para o Lumen. O `id` é o conceito Apple
  /// arquivado em base64, que volta em `readDoseEvents` para filtrar as doses.
  private func readMedications(result: @escaping FlutterResult) {
    guard #available(iOS 26.0, *), HKHealthStore.isHealthDataAvailable() else {
      result([])
      return
    }
    var collected: [[String: Any]] = []
    let query = HKUserAnnotatedMedicationQuery(
      predicate: nil,
      limit: HKObjectQueryNoLimit
    ) { _, annotated, done, error in
      if let error {
        NSLog("[HealthKitBridge] readMedications: \(error.localizedDescription)")
        Self.reply(result, collected)
        return
      }
      if let annotated, let item = Self.medicationMap(annotated) {
        collected.append(item)
      }
      if done {
        Self.reply(result, collected)
      }
    }
    store.execute(query)
  }

  /// Doses marcadas no app Saúde para um remédio, no intervalo pedido. Só
  /// tomada, pulada e adiada saem daqui; o Dart decide o que entra no Lumen.
  private func readDoseEvents(args: [String: Any]?, result: @escaping FlutterResult) {
    guard #available(iOS 26.0, *),
          let args,
          let encoded = args["medicationId"] as? String,
          let startMs = args["startMs"] as? Int,
          let endMs = args["endMs"] as? Int,
          let concept = Self.unarchiveConcept(encoded)
    else {
      result([])
      return
    }

    let start = Date(timeIntervalSince1970: Double(startMs) / 1000.0)
    let end = Date(timeIntervalSince1970: Double(endMs) / 1000.0)
    let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
      HKQuery.predicateForMedicationDoseEvent(medicationConceptIdentifier: concept),
      HKQuery.predicateForSamples(withStart: start, end: end, options: []),
    ])
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

    let query = HKSampleQuery(
      sampleType: HKObjectType.medicationDoseEventType(),
      predicate: predicate,
      limit: HKObjectQueryNoLimit,
      sortDescriptors: [sort]
    ) { _, samples, error in
      if let error {
        NSLog("[HealthKitBridge] readDoseEvents: \(error.localizedDescription)")
        Self.reply(result, [])
        return
      }
      let mapped: [[String: Any]] = (samples as? [HKMedicationDoseEvent] ?? []).compactMap { event in
        guard let status = Self.doseStatus(event.logStatus) else { return nil }
        var item: [String: Any] = [
          "status": status,
          "timestampMs": Int(event.startDate.timeIntervalSince1970 * 1000),
        ]
        if let scheduled = event.scheduledDate {
          item["scheduledMs"] = Int(scheduled.timeIntervalSince1970 * 1000)
        }
        return item
      }
      Self.reply(result, mapped)
    }
    store.execute(query)
  }

  @available(iOS 26.0, *)
  private static func medicationMap(_ annotated: HKUserAnnotatedMedication) -> [String: Any]? {
    let concept = annotated.medication
    guard let id = archiveConcept(concept.identifier) else { return nil }
    var item: [String: Any] = [
      "id": id,
      "name": concept.displayText,
      "form": concept.generalForm.rawValue,
      "isActive": !annotated.isArchived,
    ]
    if let nickname = annotated.nickname, !nickname.isEmpty {
      item["nickname"] = nickname
    }
    if let rxNorm = concept.relatedCodings.first(where: { $0.system == rxNormSystem }) {
      item["rxNormCode"] = rxNorm.code
    }
    return item
  }

  @available(iOS 26.0, *)
  private static func doseStatus(_ status: HKMedicationDoseEvent.LogStatus) -> String? {
    switch status {
    case .taken:
      return "taken"
    case .skipped:
      return "skipped"
    case .snoozed:
      return "snoozed"
    default:
      return nil
    }
  }

  /// O conceito não expõe texto; o arquivo seguro é o identificador estável.
  @available(iOS 26.0, *)
  private static func archiveConcept(_ identifier: HKHealthConceptIdentifier) -> String? {
    guard let data = try? NSKeyedArchiver.archivedData(
      withRootObject: identifier,
      requiringSecureCoding: true
    ) else {
      return nil
    }
    return data.base64EncodedString()
  }

  @available(iOS 26.0, *)
  private static func unarchiveConcept(_ encoded: String) -> HKHealthConceptIdentifier? {
    guard let data = Data(base64Encoded: encoded) else { return nil }
    return try? NSKeyedUnarchiver.unarchivedObject(
      ofClass: HKHealthConceptIdentifier.self,
      from: data
    )
  }

  // MARK: - State of Mind

  private func writeStateOfMind(args: [String: Any]?, result: @escaping FlutterResult) {
    guard #available(iOS 18.0, *) else {
      result(false)
      return
    }
    guard let args,
          let valence = args["valence"] as? Double,
          let timestampMs = args["timestampMs"] as? Int
    else {
      result(false)
      return
    }

    let kindStr = args["kind"] as? String ?? "dailyMood"
    let kind: HKStateOfMind.Kind = kindStr == "momentary" ? .momentaryEmotion : .dailyMood
    let labels = Self.mapLabels(args["labels"] as? [String] ?? [])
    let associations = Self.mapAssociations(args["associations"] as? [String] ?? [])
    let date = Date(timeIntervalSince1970: Double(timestampMs) / 1000.0)

    let sample = HKStateOfMind(
      date: date,
      kind: kind,
      valence: valence,
      labels: labels,
      associations: associations
    )

    store.save(sample) { success, error in
      if let error {
        NSLog("[HealthKitBridge] writeStateOfMind: \(error.localizedDescription)")
      }
      Self.reply(result, success)
    }
  }

  private func readStateOfMind(args: [String: Any]?, result: @escaping FlutterResult) {
    guard #available(iOS 18.0, *) else {
      result([])
      return
    }
    guard let args,
          let startMs = args["startMs"] as? Int,
          let endMs = args["endMs"] as? Int
    else {
      result([])
      return
    }

    let start = Date(timeIntervalSince1970: Double(startMs) / 1000.0)
    let end = Date(timeIntervalSince1970: Double(endMs) / 1000.0)
    let type = HKObjectType.stateOfMindType()
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

    let query = HKSampleQuery(
      sampleType: type,
      predicate: predicate,
      limit: HKObjectQueryNoLimit,
      sortDescriptors: [sort]
    ) { _, samples, error in
      if let error {
        NSLog("[HealthKitBridge] readStateOfMind: \(error.localizedDescription)")
        Self.reply(result, [])
        return
      }
      let mapped: [[String: Any]] = (samples as? [HKStateOfMind] ?? []).map { sample in
        [
          "kind": sample.kind == .momentaryEmotion ? "momentary" : "dailyMood",
          "valence": sample.valence,
          "labels": sample.labels.map { Self.labelId($0) },
          "associations": sample.associations.map { Self.associationId($0) },
          "timestampMs": Int(sample.startDate.timeIntervalSince1970 * 1000),
        ]
      }
      Self.reply(result, mapped)
    }
    store.execute(query)
  }

  // MARK: - Quantity daily aggregates

  private func readQuantityDaily(
    identifier: HKQuantityTypeIdentifier,
    unit: HKUnit,
    cumulative: Bool,
    args: [String: Any]?,
    result: @escaping FlutterResult
  ) {
    guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier),
          let args,
          let startMs = args["startMs"] as? Int,
          let endMs = args["endMs"] as? Int
    else {
      result([:])
      return
    }

    let start = Date(timeIntervalSince1970: Double(startMs) / 1000.0)
    let end = Date(timeIntervalSince1970: Double(endMs) / 1000.0)
    var interval = DateComponents()
    interval.day = 1

    let query = HKStatisticsCollectionQuery(
      quantityType: quantityType,
      quantitySamplePredicate: HKQuery.predicateForSamples(
        withStart: start,
        end: end,
        options: .strictStartDate
      ),
      options: cumulative ? .cumulativeSum : .discreteAverage,
      anchorDate: Calendar.current.startOfDay(for: start),
      intervalComponents: interval
    )

    query.initialResultsHandler = { _, collection, error in
      if let error {
        NSLog("[HealthKitBridge] quantity \(identifier.rawValue): \(error.localizedDescription)")
        Self.reply(result, [:])
        return
      }
      var out: [String: Double] = [:]
      let formatter = DateFormatter()
      formatter.calendar = Calendar(identifier: .gregorian)
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.dateFormat = "yyyy-MM-dd"

      collection?.enumerateStatistics(from: start, to: end) { stats, _ in
        let key = formatter.string(from: stats.startDate)
        if cumulative {
          if let sum = stats.sumQuantity()?.doubleValue(for: unit) {
            out[key] = sum
          }
        } else if let avg = stats.averageQuantity()?.doubleValue(for: unit) {
          out[key] = avg
        }
      }
      Self.reply(result, out)
    }
    store.execute(query)
  }

  // MARK: - Mapping helpers

  @available(iOS 18.0, *)
  private static func mapLabels(_ ids: [String]) -> [HKStateOfMind.Label] {
    ids.compactMap { id in
      switch id {
      case "amazed": return .amazed
      case "amused": return .amused
      case "angry": return .angry
      case "annoyed": return .annoyed
      case "anxious": return .anxious
      case "ashamed": return .ashamed
      case "brave": return .brave
      case "calm": return .calm
      case "confident": return .confident
      case "content": return .content
      case "disappointed": return .disappointed
      case "discouraged": return .discouraged
      case "disgusted": return .disgusted
      case "drained": return .drained
      case "embarrassed": return .embarrassed
      case "excited": return .excited
      case "frustrated": return .frustrated
      case "grateful": return .grateful
      case "guilty": return .guilty
      case "happy": return .happy
      case "hopeful": return .hopeful
      case "hopeless": return .hopeless
      case "indifferent": return .indifferent
      case "irritated": return .irritated
      case "jealous": return .jealous
      case "joyful": return .joyful
      case "lonely": return .lonely
      case "overwhelmed": return .overwhelmed
      case "passionate": return .passionate
      case "peaceful": return .peaceful
      case "proud": return .proud
      case "relieved": return .relieved
      case "sad": return .sad
      case "satisfied": return .satisfied
      case "scared": return .scared
      case "stressed": return .stressed
      case "surprised": return .surprised
      case "worried": return .worried
      default: return nil
      }
    }
  }

  @available(iOS 18.0, *)
  private static func labelId(_ label: HKStateOfMind.Label) -> String {
    switch label {
    case .amazed: return "amazed"
    case .amused: return "amused"
    case .angry: return "angry"
    case .annoyed: return "annoyed"
    case .anxious: return "anxious"
    case .ashamed: return "ashamed"
    case .brave: return "brave"
    case .calm: return "calm"
    case .confident: return "confident"
    case .content: return "content"
    case .disappointed: return "disappointed"
    case .discouraged: return "discouraged"
    case .disgusted: return "disgusted"
    case .drained: return "drained"
    case .embarrassed: return "embarrassed"
    case .excited: return "excited"
    case .frustrated: return "frustrated"
    case .grateful: return "grateful"
    case .guilty: return "guilty"
    case .happy: return "happy"
    case .hopeful: return "hopeful"
    case .hopeless: return "hopeless"
    case .indifferent: return "indifferent"
    case .irritated: return "irritated"
    case .jealous: return "jealous"
    case .joyful: return "joyful"
    case .lonely: return "lonely"
    case .overwhelmed: return "overwhelmed"
    case .passionate: return "passionate"
    case .peaceful: return "peaceful"
    case .proud: return "proud"
    case .relieved: return "relieved"
    case .sad: return "sad"
    case .satisfied: return "satisfied"
    case .scared: return "scared"
    case .stressed: return "stressed"
    case .surprised: return "surprised"
    case .worried: return "worried"
    @unknown default: return "unknown"
    }
  }

  @available(iOS 18.0, *)
  private static func mapAssociations(_ ids: [String]) -> [HKStateOfMind.Association] {
    ids.compactMap { id in
      switch id {
      case "community": return .community
      case "currentEvents": return .currentEvents
      case "dating": return .dating
      case "education": return .education
      case "family": return .family
      case "fitness": return .fitness
      case "friends": return .friends
      case "health": return .health
      case "hobbies": return .hobbies
      case "identity": return .identity
      case "money": return .money
      case "partner": return .partner
      case "selfCare": return .selfCare
      case "spirituality": return .spirituality
      case "tasks": return .tasks
      case "travel": return .travel
      case "weather": return .weather
      case "work": return .work
      default: return nil
      }
    }
  }

  @available(iOS 18.0, *)
  private static func associationId(_ association: HKStateOfMind.Association) -> String {
    switch association {
    case .community: return "community"
    case .currentEvents: return "currentEvents"
    case .dating: return "dating"
    case .education: return "education"
    case .family: return "family"
    case .fitness: return "fitness"
    case .friends: return "friends"
    case .health: return "health"
    case .hobbies: return "hobbies"
    case .identity: return "identity"
    case .money: return "money"
    case .partner: return "partner"
    case .selfCare: return "selfCare"
    case .spirituality: return "spirituality"
    case .tasks: return "tasks"
    case .travel: return "travel"
    case .weather: return "weather"
    case .work: return "work"
    @unknown default: return "unknown"
    }
  }
}
