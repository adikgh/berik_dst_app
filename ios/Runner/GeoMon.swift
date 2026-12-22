import CoreLocation
import CoreMotion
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
  private let near = NearWatch()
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
  private var lang: String { store.string(forKey: "att_lang") ?? "kz" }

  // MARK: басқару

  func start() {
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyBest
    NotificationCenter.default.addObserver(
      self, selector: #selector(resync), name: UIApplication.didBecomeActiveNotification, object: nil)
    if shift && permitted { manager.startMonitoringSignificantLocationChanges() }
    near.changed = { [weak self] at in self?.judge(at) }
    // 1.3.0 нұсқасынан қалған сұрақ хабарламалары: енді жұмысшыдан себеп сұралмайды
    let old = ["att_back", "att_exit"]
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: old)
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: old)
    setNear()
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
    store.set(a["near"] as? Bool ?? false, forKey: "att_near")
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
    setNear()
    checkPermission()
    resync()
  }

  /// Аймақ бақылауы ~100 метрден ғана біледі, жақындағы дүкенге шыққанды смена кезінде NearWatch қарайды
  private func setNear() {
    near.set(shift && permitted && store.bool(forKey: "att_near") ? places : [])
  }

  func clear() {
    for r in manager.monitoredRegions { manager.stopMonitoring(for: r) }
    manager.stopMonitoringSignificantLocationChanges()
    near.set([])
    for k in ["server", "token", "lang", "places", "shift", "quiet", "near", "away", "states", "inside", "queue", "geo_off", "hello"] {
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
    setNear()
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
  func locationManager(_ m: CLLocationManager, didExitRegion region: CLRegion) {
    near.forget()  // iOS-тың өзі «шықты» десе, ескі дәл өлшем күшін жояды
    mark(region.identifier, false)
  }

  // MARK: оқиғалар

  /// Бірнеше орын болса, «шықты» деген бәрінен шыққаны
  private func mark(_ id: String, _ isIn: Bool) {
    states[id] = isIn
    judge(Date(), place: Int(id))
  }

  /// Дәл өлшем (NearWatch) бар кезде сол шешеді, жоқ болса iOS аймақтары
  private func judge(_ at: Date, place: Int? = nil) {
    let now: Bool
    if let n = near.verdict {
      now = n
    } else {
      now = states.values.contains(true)
      if !now, places.contains(where: { states["\($0["id"] ?? "")"] == nil }) { return }
    }
    let was = inside
    guard was != now else { return }
    inside = now
    guard let was else { return }
    if shift {
      add(now ? "enter" : "exit", place: place, at: at)
    } else if now, Date().timeIntervalSince1970 - store.double(forKey: "att_hello") > 4 * 3600 {
      store.set(Date().timeIntervalSince1970, forKey: "att_hello")
      notify("att_enter", t("Жұмыс орнына келдіңіз", "Вы на рабочем месте", "You are at work", "Ish joyiga keldingiz", "Жумуш ордуна келдиңиз"),
        t("Программаны ашып, «Келдім» деп белгілеңіз.", "Откройте программу и отметьте «Пришёл».", "Open the app and tap “I’m here”.", "Ilovani ochib, «Keldim»ni bosing.", "Программаны ачып, «Келдим» деп белгилеңиз."))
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

  private func add(_ kind: String, place: Int?, at: Date = Date()) {
    var e: [String: Any] = ["k": kind, "t": Int(at.timeIntervalSince1970)]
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

  private func t(_ kz: String, _ ru: String, _ en: String, _ uz: String, _ ky: String) -> String { ["ru": ru, "en": en, "uz": uz, "ky": ky][lang] ?? kz }

  private func notify(_ id: String, _ title: String, _ text: String) {
    let c = UNMutableNotificationContent()
    c.title = title
    c.body = text
    c.sound = .default
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }
}

/// Смена кезінде жақын жерге шыққанды байқау. GPS үнемі толық қосулы тұрмайды: қозғалыс датчигі адам жүре бастады десе ғана
/// 15 секундқа дәл өлшейді, отырса 5 минутта бір. Датчикке рұқсат жоқ болса әр 2-3 минутта бір өлшейді. Бір өлшемге сенбейді, «шықты» деп екі рет қатар шыққанда ғана айтады. Координат сақталмайды.
final class NearWatch: NSObject, CLLocationManagerDelegate {
  /// Күй ауысқан уақыт
  var changed: ((Date) -> Void)?

  private let manager = CLLocationManager()
  private let motion = CMMotionActivityManager()
  /// true жүріп барады, false орнында, nil датчик жоқ не рұқсат берілмеген
  private var moving: Bool?
  private var places: [(CLLocation, Double)] = []
  private var state: Bool?
  private var stateAt = Date.distantPast
  private var suspect: Date?
  private var best: CLLocation?
  private var burstEnd: Timer?
  private var next: Timer?
  private var lastBurst = Date.distantPast

  /// true ішінде, false сыртта, nil дәл өлшем жоқ не ескірген
  var verdict: Bool? {
    guard let state, Date().timeIntervalSince(stateAt) < (state ? 600 : 3600) else { return nil }
    return state
  }

  func forget() {
    state = nil
    if !places.isEmpty { burst() }
  }

  func set(_ list: [[String: Any]]) {
    let was = places.isEmpty
    places = list.compactMap { p in
      guard let lat = (p["lat"] as? NSNumber)?.doubleValue, let lon = (p["lon"] as? NSNumber)?.doubleValue,
        let r = (p["radius"] as? NSNumber)?.doubleValue
      else { return nil }
      return (CLLocation(latitude: lat, longitude: lon), r)
    }
    if places.isEmpty {
      burstEnd?.invalidate()
      next?.invalidate()
      burstEnd = nil
      next = nil
      state = nil
      suspect = nil
      moving = nil
      if !was {
        manager.stopUpdatingLocation()
        motion.stopActivityUpdates()
      }
    } else if was {
      manager.delegate = self
      manager.allowsBackgroundLocationUpdates = true
      manager.pausesLocationUpdatesAutomatically = false
      manager.activityType = .other
      manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
      manager.startUpdatingLocation()
      burst()
      if CMMotionActivityManager.isActivityAvailable() {
        motion.startActivityUpdates(to: .main) { [weak self] a in
          if let a { self?.felt(a) }
        }
      }
    }
  }

  /// Датчиктен тек «жүре бастады / тоқтады» алынады, қадамы да, ізі де жазылмайды
  private func felt(_ a: CMMotionActivity) {
    guard !places.isEmpty, a.confidence != .low else { return }
    let now: Bool
    if a.walking || a.running || a.cycling || a.automotive { now = true } else if a.stationary { now = false } else { return }
    guard now != moving else { return }
    moving = now
    guard now, burstEnd == nil else { return }
    let wait = 40 - Date().timeIntervalSince(lastBurst)
    wait <= 0 ? burst() : plan(wait)
  }

  private func plan(_ wait: TimeInterval) {
    next?.invalidate()
    next = Timer.scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in self?.burst() }
  }

  private func burst() {
    guard burstEnd == nil else { return }
    next?.invalidate()
    next = nil
    best = nil
    lastBurst = Date()
    manager.desiredAccuracy = kCLLocationAccuracyBest
    burstEnd = Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { [weak self] _ in self?.finish() }
  }

  private func finish() {
    burstEnd?.invalidate()
    burstEnd = nil
    guard !places.isEmpty else { return }
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    if let best { decide(best) }
    let idle: TimeInterval = moving == nil ? 150 : (moving! ? 45 : 300)
    plan(suspect != nil && state != false ? 15 : (state == false ? 45 : idle))
  }

  private func outside(_ l: CLLocation) -> Bool {
    places.allSatisfy { l.distance(from: $0.0) - l.horizontalAccuracy > $0.1 + 5 }
  }

  private func decide(_ l: CLLocation) {
    guard l.horizontalAccuracy <= 50 else { return }
    if outside(l) {
      let first = suspect ?? l.timestamp
      suspect = first
      if state == false {
        stateAt = Date()
      } else if l.timestamp.timeIntervalSince(first) >= 10 {
        put(false, first)
      }
    } else if places.contains(where: { l.distance(from: $0.0) - min(l.horizontalAccuracy, 25) <= $0.1 }) {
      suspect = nil
      put(true, l.timestamp)
    }
  }

  private func put(_ isIn: Bool, _ at: Date) {
    let same = state == isIn
    state = isIn
    stateAt = Date()
    if !same { changed?(at) }
  }

  func locationManager(_ m: CLLocationManager, didUpdateLocations list: [CLLocation]) {
    guard !places.isEmpty else { return }
    for l in list where l.horizontalAccuracy >= 0 && abs(l.timestamp.timeIntervalSinceNow) < 15 {
      if burstEnd != nil {
        // Ең дәл өлшем алынады; дәлдігі бірдей болса, жаңасы
        if l.timestamp >= lastBurst, best == nil || l.horizontalAccuracy <= best!.horizontalAccuracy { best = l }
      } else if state != false, outside(l), Date().timeIntervalSince(lastBurst) > 30 {
        burst()  // шамамен өлшегеннің өзі алыс көрсетіп тұр
      }
    }
  }

  func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {}
}
