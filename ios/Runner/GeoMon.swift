import CoreLocation
import UIKit
import UserNotifications

/// Жұмыс аймағын бақылау. iOS аймақтан шыққанда/кіргенде программаны фонда өзі оятады.
/// Тек смена ашық кезде оқиға жазылады; координат сақталмайды және серверге жіберілмейді, тек «шықты / кірді» мен уақыты.
final class GeoMon: NSObject, CLLocationManagerDelegate {
  static let shared = GeoMon()

  /// Сервер GPS қатесіне 50 метр қосады (att::near), бақылау да солай: шекарада тұрғанда жалған «шықты» болмайды
  private static let margin = 50.0

  private let manager = CLLocationManager()
  private let store = UserDefaults.standard
  private var fixDone: ((Result<[String: Any], AttError>) -> Void)?
  private var fixBest: CLLocation?
  private var fixTimer: Timer?
  private var askDone: (() -> Void)?
  private var sending = false

  // MARK: телефонда сақталатын күй

  private var places: [[String: Any]] {
    get { store.array(forKey: "att_places") as? [[String: Any]] ?? [] }
    set { store.set(newValue, forKey: "att_places") }
  }
  private var shift: Bool {
    get { store.bool(forKey: "att_shift") }
    set { store.set(newValue, forKey: "att_shift") }
  }
  /// Әр аймақтың соңғы белгілі күйі: ішінде / сыртында
  private var states: [String: Bool] {
    get { store.dictionary(forKey: "att_states") as? [String: Bool] ?? [:] }
    set { store.set(newValue, forKey: "att_states") }
  }
  /// Соңғы жазылған жалпы күй: кемі бір аймақтың ішінде ме; nil болса әлі белгісіз
  private var inside: Bool? {
    get { store.object(forKey: "att_inside") as? Bool }
    set { if let newValue { store.set(newValue, forKey: "att_inside") } else { store.removeObject(forKey: "att_inside") } }
  }
  private var queue: [[String: Any]] {
    get { store.array(forKey: "att_queue") as? [[String: Any]] ?? [] }
    set { store.set(newValue, forKey: "att_queue") }
  }
  private var ru: Bool { store.string(forKey: "att_lang") == "ru" }

  // MARK: басқару

  func start() {
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyBest
    NotificationCenter.default.addObserver(
      self, selector: #selector(resync), name: UIApplication.didBecomeActiveNotification, object: nil)
    if shift && permitted { manager.startMonitoringSignificantLocationChanges() }
    send()
  }

  var permission: [String: Any] {
    ["always": manager.authorizationStatus == .authorizedAlways, "precise": manager.accuracyAuthorization == .fullAccuracy]
  }
  private var permitted: Bool {
    manager.authorizationStatus == .authorizedAlways && manager.accuracyAuthorization == .fullAccuracy
  }

  func config(_ a: [String: Any]) {
    store.set(a["server"] as? String, forKey: "att_server")
    store.set(a["token"] as? String, forKey: "att_token")
    store.set(a["lang"] as? String, forKey: "att_lang")
    places = a["places"] as? [[String: Any]] ?? []
    store.set(a["quiet"] as? Bool ?? false, forKey: "att_quiet")
    let on = a["shift"] as? Bool ?? false
    if on != shift {
      shift = on
      store.removeObject(forKey: "att_geo_off")
      // «Келдім» аймақ ішінде ғана өтеді, сондықтан смена «ішінде» деп басталады
      states = [:]
      inside = on ? true : nil
    }
    var keep = Set<String>()
    for p in places {
      guard let id = p["id"], let lat = (p["lat"] as? NSNumber)?.doubleValue, let lon = (p["lon"] as? NSNumber)?.doubleValue,
        let r = (p["radius"] as? NSNumber)?.doubleValue
      else { continue }
      let region = CLCircularRegion(
        center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
        radius: min(max(100, r + GeoMon.margin), manager.maximumRegionMonitoringDistance), identifier: "\(id)")
      region.notifyOnEntry = true
      region.notifyOnExit = true
      keep.insert(region.identifier)
      let old = manager.monitoredRegions.first { $0.identifier == region.identifier } as? CLCircularRegion
      if old == nil || old!.center.latitude != lat || old!.center.longitude != lon || old!.radius != region.radius {
        manager.startMonitoring(for: region)
      }
    }
    for old in manager.monitoredRegions where !keep.contains(old.identifier) {
      manager.stopMonitoring(for: old)
      states[old.identifier] = nil
    }
    if shift { manager.startMonitoringSignificantLocationChanges() } else { manager.stopMonitoringSignificantLocationChanges() }
    checkPermission()
    resync()
  }

  func clear() {
    for r in manager.monitoredRegions { manager.stopMonitoring(for: r) }
    manager.stopMonitoringSignificantLocationChanges()
    for k in ["server", "token", "lang", "places", "shift", "quiet", "states", "inside", "queue", "geo_off", "hello"] {
      store.removeObject(forKey: "att_" + k)
    }
  }

  /// iOS өткізіп алған шығу-кіру болса, программа ашылғанда қайта анықталады
  @objc private func resync() {
    checkPermission()
    for r in manager.monitoredRegions { manager.requestState(for: r) }
    send()
  }

  // MARK: бір реттік дәл орын («Келдім» / «Кеттім»)

  func locate(_ done: @escaping (Result<[String: Any], AttError>) -> Void) {
    guard fixDone == nil else { return done(.failure(AttError(code: "no_gps"))) }
    fixDone = done
    fixBest = nil
    switch manager.authorizationStatus {
    case .notDetermined: manager.requestWhenInUseAuthorization()
    case .denied, .restricted: finishFix(.failure(AttError(code: "loc_denied")))
    default: beginFix()
    }
  }

  private func beginFix() {
    if manager.accuracyAuthorization == .reducedAccuracy {
      manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "checkin") { [weak self] _ in
        DispatchQueue.main.async { self?.runFix() }
      }
    } else {
      runFix()
    }
  }

  private func runFix() {
    guard fixDone != nil, fixTimer == nil else { return }
    manager.startUpdatingLocation()
    fixTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in self?.endFix() }
  }

  private func endFix() {
    guard let l = fixBest else { return finishFix(.failure(AttError(code: "no_gps"))) }
    let info = l.sourceInformation
    finishFix(.success([
      "lat": l.coordinate.latitude, "lon": l.coordinate.longitude, "acc": Int(l.horizontalAccuracy.rounded(.up)),
      "mock": info?.isSimulatedBySoftware ?? false,
    ]))
  }

  private func finishFix(_ r: Result<[String: Any], AttError>) {
    fixTimer?.invalidate()
    fixTimer = nil
    manager.stopUpdatingLocation()
    let done = fixDone
    fixDone = nil
    done?(r)
  }

  func askAlways(_ done: @escaping () -> Void) {
    if manager.authorizationStatus != .authorizedWhenInUse || store.bool(forKey: "att_asked") {
      // iOS бұл терезені бір-ақ рет көрсетеді, кейін тек Баптаулардан қосылады
      if manager.authorizationStatus != .authorizedAlways, let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      return done()
    }
    store.set(true, forKey: "att_asked")
    askDone = done
    manager.requestAlwaysAuthorization()
    DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.finishAsk() }
  }

  private func finishAsk() {
    let done = askDone
    askDone = nil
    done?()
  }

  // MARK: CLLocationManagerDelegate

  func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
    if fixDone != nil, fixTimer == nil {
      switch m.authorizationStatus {
      case .notDetermined: break
      case .denied, .restricted: finishFix(.failure(AttError(code: "loc_denied")))
      default: beginFix()
      }
    }
    if m.authorizationStatus == .authorizedAlways { finishAsk() }
    checkPermission()
  }

  func locationManager(_ m: CLLocationManager, didUpdateLocations list: [CLLocation]) {
    guard fixDone != nil else {
      // Алысқа жылжыды: аймақ күйін қайта сұраймыз
      for r in m.monitoredRegions { m.requestState(for: r) }
      return
    }
    for l in list where l.horizontalAccuracy >= 0 && abs(l.timestamp.timeIntervalSinceNow) < 15 {
      if fixBest == nil || l.horizontalAccuracy <= fixBest!.horizontalAccuracy { fixBest = l }
    }
    if let b = fixBest, b.horizontalAccuracy <= 20 { endFix() }
  }

  func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {}

  func locationManager(_ m: CLLocationManager, didStartMonitoringFor region: CLRegion) { m.requestState(for: region) }

  func locationManager(_ m: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
    if state != .unknown { mark(region.identifier, state == .inside) }
  }

  func locationManager(_ m: CLLocationManager, didEnterRegion region: CLRegion) { mark(region.identifier, true) }
  func locationManager(_ m: CLLocationManager, didExitRegion region: CLRegion) { mark(region.identifier, false) }

  // MARK: оқиғалар

  /// Бірнеше орын болса, «шықты» деген бәрінен шыққаны
  private func mark(_ id: String, _ isIn: Bool) {
    states[id] = isIn
    let now = states.values.contains(true)
    if !now, places.contains(where: { states["\($0["id"] ?? "")"] == nil }) { return }
    let was = inside
    guard was != now else { return }
    inside = now
    guard let was else { return }
    if shift {
      add(now ? "enter" : "exit", place: Int(id))
      // курьер жұмысы үшін шығады, оған ескерту керек емес
      if was, !store.bool(forKey: "att_quiet") {
        notify("att_exit", t("Жұмыс аймағынан шықтыңыз", "Вы вышли из рабочей зоны"),
          t("Жұмысыңыз бітсе, «Кеттім» деп белгілеңіз.", "Если рабочий день закончен, отметьте «Ушёл»."))
      }
    } else if now, Date().timeIntervalSince1970 - store.double(forKey: "att_hello") > 4 * 3600 {
      store.set(Date().timeIntervalSince1970, forKey: "att_hello")
      notify("att_enter", t("Жұмыс орнына келдіңіз", "Вы на рабочем месте"),
        t("Программаны ашып, «Келдім» деп белгілеңіз.", "Откройте программу и отметьте «Пришёл»."))
    }
  }

  private func checkPermission() {
    guard shift, manager.authorizationStatus != .notDetermined else { return }
    let off = !permitted
    if off != store.bool(forKey: "att_geo_off") {
      store.set(off, forKey: "att_geo_off")
      add(off ? "geo_off" : "geo_on", place: nil)
    }
  }

  private func add(_ kind: String, place: Int?) {
    var e: [String: Any] = ["k": kind, "t": Int(Date().timeIntervalSince1970)]
    if let place { e["place"] = place }
    queue = Array((queue + [e]).suffix(200))
    send()
  }

  /// Кезектегі оқиғаларды серверге жіберу. Интернет болмаса кезекте қалып, келесі жолы кетеді
  private func send() {
    let list = queue
    guard !sending, !list.isEmpty, let server = store.string(forKey: "att_server"), let token = store.string(forKey: "att_token"),
      let url = URL(string: server + "/api/?a=att_ev"), let body = try? JSONSerialization.data(withJSONObject: ["events": list])
    else { return }
    sending = true
    var task = UIBackgroundTaskIdentifier.invalid
    let end = {
      if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
      task = .invalid
    }
    task = UIApplication.shared.beginBackgroundTask(expirationHandler: end)
    var req = URLRequest(url: url, timeoutInterval: 20)
    req.httpMethod = "POST"
    req.httpBody = body
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
    req.setValue(token, forHTTPHeaderField: "X-Token")
    URLSession.shared.dataTask(with: req) { [weak self] data, response, _ in
      let ok = (response as? HTTPURLResponse)?.statusCode == 200
        && ((data.flatMap { try? JSONSerialization.jsonObject(with: $0) }) as? [String: Any])?["ok"] as? Bool == true
      DispatchQueue.main.async {
        self?.sending = false
        if ok, let self {
          self.queue = Array(self.queue.dropFirst(list.count))
          if !self.queue.isEmpty { self.send() }
        }
        end()
      }
    }.resume()
  }

  private func t(_ kz: String, _ ruText: String) -> String { ru ? ruText : kz }

  private func notify(_ id: String, _ title: String, _ text: String) {
    let c = UNMutableNotificationContent()
    c.title = title
    c.body = text
    c.sound = .default
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }
}
