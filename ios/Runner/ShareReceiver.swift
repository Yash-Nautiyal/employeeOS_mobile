import Flutter
import UIKit

/// Receives shares written by the Share Extension and hands them to Dart using the
/// same channel contract as Android:
///   - MethodChannel `employeeos/share/methods`, `getInitialShare` -> payload or nil
///     (cleared after it is returned once)
///   - EventChannel `employeeos/share/events` -> payloads while the app is running
///   - payload: {"files": [{"path", "name", "mime", "size"}], "text": String?}
///
/// The extension leaves `pending_share.json` plus `shared/<uuid>/` in the App Group
/// container. We move the files into this app's own Caches dir (`shared/<uuid>/`, the
/// same layout as Android's cacheDir) and delete the JSON, so each share is delivered
/// exactly once, even if the app was killed before it could pick it up.
///
/// Registered as a plugin so it gets both the old app-delegate callbacks and the
/// newer UIScene callbacks, whichever lifecycle the app runs with.
final class ShareReceiver: NSObject, FlutterPlugin, FlutterStreamHandler {
  private static let appGroup = "group.com.yashnautiyal.employeeos"

  private var eventSink: FlutterEventSink?
  /// A share that arrived while nobody was listening; returned by `getInitialShare`.
  private var pending: [String: Any]?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = ShareReceiver()
    let methods = FlutterMethodChannel(
      name: "employeeos/share/methods", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methods)
    FlutterEventChannel(name: "employeeos/share/events", binaryMessenger: registrar.messenger())
      .setStreamHandler(instance)
    registrar.addApplicationDelegate(instance)
    if #available(iOS 13.0, *) { registrar.addSceneDelegate(instance) }

    // Cold start (from employeeos://share or a share left over from earlier).
    instance.consumePendingShare()
  }

  // MARK: - Channels

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "getInitialShare" else { return result(FlutterMethodNotImplemented) }
    consumePendingShare()
    result(pending)
    pending = nil
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    eventSink = events
    if let pending {
      events(pending)
      self.pending = nil
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  // MARK: - App lifecycle (used when the app has no UIScene manifest)

  func application(
    _ application: UIApplication, open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    guard Self.isShareURL(url) else { return false }
    consumePendingShare()
    return true
  }

  // Also covers "Open EmployeeOS to finish sharing": the user opens the app by hand.
  func applicationWillEnterForeground(_ application: UIApplication) {
    consumePendingShare()
  }

  // MARK: - Reading the extension's hand-off

  private static func isShareURL(_ url: URL) -> Bool {
    url.scheme == "employeeos" && url.host == "share"
  }

  /// Reads `pending_share.json`, moves its files into Caches, and delivers it.
  /// Safe to call often: it does nothing when there is no JSON.
  private func consumePendingShare() {
    let fm = FileManager.default
    guard let container = fm.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup)
    else { return }
    let jsonURL = container.appendingPathComponent("pending_share.json")
    guard let data = try? Data(contentsOf: jsonURL) else { return }
    // Delete first: a corrupt or half-handled share must not be retried forever.
    try? fm.removeItem(at: jsonURL)

    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
    else { return }

    var files: [[String: Any]] = []
    var movedDirs = Set<String>()
    for file in json["files"] as? [[String: Any]] ?? [] {
      // `path` is "shared/<uuid>/<name>", relative to the App Group container.
      guard let relative = file["path"] as? String, !relative.contains("..") else { continue }
      let relativeDir = (relative as NSString).deletingLastPathComponent

      if !movedDirs.contains(relativeDir) {
        let source = container.appendingPathComponent(relativeDir, isDirectory: true)
        let dest = caches.appendingPathComponent(relativeDir, isDirectory: true)
        try? fm.createDirectory(
          at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fm.removeItem(at: dest)
        // Same volume, so this is a cheap rename, not a copy.
        guard (try? fm.moveItem(at: source, to: dest)) != nil else { continue }
        movedDirs.insert(relativeDir)
      }

      let path = caches.appendingPathComponent(relative).path
      guard fm.fileExists(atPath: path) else { continue }
      var entry = file
      entry["path"] = path
      files.append(entry)
    }

    let text = json["text"] as? String
    guard !files.isEmpty || text != nil else { return }
    deliver(["files": files, "text": (text as Any?) ?? NSNull()])
  }

  private func deliver(_ payload: [String: Any]) {
    if let eventSink {
      eventSink(payload)
    } else {
      pending = payload  // latest share wins, like Android's single initial intent
    }
  }
}

// MARK: - Scene lifecycle (used when Info.plist has a UIApplicationSceneManifest)

@available(iOS 13.0, *)
extension ShareReceiver: FlutterSceneLifeCycleDelegate {
  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    let urls = connectionOptions?.urlContexts.map(\.url) ?? []
    guard urls.contains(where: Self.isShareURL) else { return false }
    consumePendingShare()
    return true
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    guard URLContexts.contains(where: { Self.isShareURL($0.url) }) else { return false }
    consumePendingShare()
    return true
  }

  func sceneWillEnterForeground(_ scene: UIScene) {
    consumePendingShare()
  }
}
