import UIKit
import UniformTypeIdentifiers

/// Share Extension entry point (NSExtensionPrincipalClass in Info.plist).
///
/// The extension runs in its own process with a ~120 MB memory limit, so it
/// cannot start Flutter. It only:
///   1. copies the shared items into the App Group container (`shared/<uuid>/`),
///   2. writes `pending_share.json` describing them,
///   3. opens EmployeeOS via `employeeos://share`, where AppDelegate/ShareReceiver
///      picks the JSON up and hands it to Dart.
final class ShareViewController: UIViewController {
  private static let appGroup = "group.com.yashnautiyal.employeeos"
  private static let maxItems = 10
  private static let maxFileBytes: Int64 = 25 * 1024 * 1024

  private let statusLabel = UILabel()
  private let spinner = UIActivityIndicatorView(style: .large)
  private let doneButton = UIButton(type: .system)

  /// Results are filled from NSItemProvider callbacks on background queues.
  private let lock = NSLock()
  private var files: [Int: [String: Any]] = [:]
  private var texts: [Int: String] = [:]

  override func viewDidLoad() {
    super.viewDidLoad()
    buildUI()
    collectItems()
  }

  // MARK: - Reading the shared items

  private func collectItems() {
    guard let container = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: Self.appGroup)
    else {
      // App Group entitlement missing or not provisioned.
      showMessage("Sharing isn't set up for EmployeeOS on this device.")
      return
    }

    let shareId = UUID().uuidString
    let relativeDir = "shared/\(shareId)"
    let dir = container.appendingPathComponent(relativeDir, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    } catch {
      showMessage("Couldn't prepare the shared items.")
      return
    }

    let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
    let providers = Array(items.flatMap { $0.attachments ?? [] }.prefix(Self.maxItems))

    let group = DispatchGroup()
    for (index, provider) in providers.enumerated() {
      group.enter()
      load(provider, into: dir, relativeDir: relativeDir, index: index) { group.leave() }
    }

    group.notify(queue: .main) { [weak self] in
      self?.finish(container: container, shareDir: dir, relativeDir: relativeDir)
    }
  }

  /// Decides whether a provider is plain text, a web URL, or a file, and loads it.
  private func load(
    _ provider: NSItemProvider, into dir: URL, relativeDir: String, index: Int,
    done: @escaping () -> Void
  ) {
    let types = provider.registeredTypeIdentifiers.compactMap { UTType($0) }
    let isFile = provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
    let fileType = types.first { $0.conforms(to: .data) && !$0.conforms(to: .url) }

    // A web link (e.g. from Safari) -> text.
    if !isFile, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
      provider.loadItem(forTypeIdentifier: UTType.url.identifier) { [weak self] item, _ in
        if let url = item as? URL, !url.isFileURL { self?.addText(url.absoluteString, at: index) }
        done()
      }
      return
    }

    // Plain text (e.g. from Notes) -> text. A .txt *file* has fileURL too and goes below.
    if !isFile, let textType = types.first(where: { $0.conforms(to: .plainText) }) {
      provider.loadItem(forTypeIdentifier: textType.identifier) { [weak self] item, _ in
        switch item {
        case let s as String: self?.addText(s, at: index)
        case let s as NSAttributedString: self?.addText(s.string, at: index)
        case let d as Data: self?.addText(String(decoding: d, as: UTF8.self), at: index)
        default: break
        }
        done()
      }
      return
    }

    guard let fileType else {
      // Only a bare file URL was offered, with no content type.
      guard isFile else { return done() }
      provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { [weak self] item, _ in
        if let url = item as? URL {
          let type = UTType(filenameExtension: url.pathExtension) ?? .data
          self?.copyFile(
            from: url, suggestedName: nil, type: type,
            into: dir, relativeDir: relativeDir, index: index)
        }
        done()
      }
      return
    }

    // loadFileRepresentation hands us a temporary file on disk, so large files are
    // never read into memory (important under the extension memory cap).
    provider.loadFileRepresentation(forTypeIdentifier: fileType.identifier) {
      [weak self] tempURL, _ in
      guard let self else { return done() }
      if let tempURL {
        // tempURL is deleted when this closure returns, so copy synchronously.
        self.copyFile(
          from: tempURL, suggestedName: provider.suggestedName, type: fileType,
          into: dir, relativeDir: relativeDir, index: index)
        done()
      } else if fileType.conforms(to: .image) {
        // Some apps (e.g. screenshot markup) only offer an in-memory UIImage.
        self.saveInMemoryImage(
          provider, into: dir, relativeDir: relativeDir, index: index, done: done)
      } else {
        done()
      }
    }
  }

  private func copyFile(
    from source: URL, suggestedName: String?, type: UTType,
    into dir: URL, relativeDir: String, index: Int
  ) {
    // Needed for file URLs from document providers; a no-op for temp files.
    let scoped = source.startAccessingSecurityScopedResource()
    defer { if scoped { source.stopAccessingSecurityScopedResource() } }

    let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
    guard size <= Self.maxFileBytes else { return }  // skip files over 25 MB

    let name = Self.uniqueName(
      Self.fileName(suggested: suggestedName ?? source.lastPathComponent, type: type), in: dir)
    let dest = dir.appendingPathComponent(name)
    // copyItem copies on disk (APFS clone where possible), not through memory.
    guard (try? FileManager.default.copyItem(at: source, to: dest)) != nil else { return }
    addFile(name: name, relativeDir: relativeDir, type: type, size: size, at: index)
  }

  private func saveInMemoryImage(
    _ provider: NSItemProvider, into dir: URL, relativeDir: String, index: Int,
    done: @escaping () -> Void
  ) {
    provider.loadItem(forTypeIdentifier: UTType.image.identifier) { [weak self] item, _ in
      defer { done() }
      guard let self, let data = (item as? UIImage)?.pngData(),
        Int64(data.count) <= Self.maxFileBytes
      else { return }
      let name = Self.uniqueName("image.png", in: dir)
      guard (try? data.write(to: dir.appendingPathComponent(name))) != nil else { return }
      self.addFile(
        name: name, relativeDir: relativeDir, type: .png, size: Int64(data.count), at: index)
    }
  }

  private func addText(_ text: String, at index: Int) {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    lock.lock()
    texts[index] = trimmed
    lock.unlock()
  }

  private func addFile(name: String, relativeDir: String, type: UTType, size: Int64, at index: Int)
  {
    let mime =
      UTType(filenameExtension: (name as NSString).pathExtension)?.preferredMIMEType
      ?? type.preferredMIMEType ?? "application/octet-stream"
    lock.lock()
    // `path` is relative to the App Group container; ShareReceiver rewrites it.
    files[index] = ["path": "\(relativeDir)/\(name)", "name": name, "mime": mime, "size": size]
    lock.unlock()
  }

  // MARK: - Handing over to the app

  private func finish(container: URL, shareDir: URL, relativeDir: String) {
    let orderedFiles = files.keys.sorted().compactMap { files[$0] }
    let text = texts.keys.sorted().compactMap { texts[$0] }.joined(separator: "\n")

    guard !orderedFiles.isEmpty || !text.isEmpty else {
      try? FileManager.default.removeItem(at: shareDir)
      showMessage("Nothing could be shared. Files must be 25 MB or smaller.")
      return
    }

    if orderedFiles.isEmpty { try? FileManager.default.removeItem(at: shareDir) }

    let payload: [String: Any] = [
      "files": orderedFiles,
      "text": text.isEmpty ? NSNull() : text,
    ]
    do {
      // A newer share replaces one the app never picked up.
      Self.removeOtherShares(in: container, keeping: shareDir)
      let json = try JSONSerialization.data(withJSONObject: payload)
      // Atomic write: the app never sees a half-written file.
      try json.write(to: container.appendingPathComponent("pending_share.json"), options: .atomic)
    } catch {
      showMessage("Couldn't prepare the shared items.")
      return
    }

    openHostApp { [weak self] opened in
      if opened {
        self?.extensionContext?.completeRequest(returningItems: nil)
      } else {
        self?.showMessage("Open EmployeeOS to finish sharing.")
      }
    }
  }

  /// UNOFFICIAL: Apple gives share extensions no API to open their host app
  /// (`extensionContext.open` only works in Today/iMessage extensions).
  /// This walks the responder chain to the UIApplication object and calls
  /// `openURL:options:completionHandler:` through the Objective-C runtime.
  /// Many apps ship this, but Apple could break it in any iOS release, and App
  /// Review may question it. If it fails, the user sees the fallback message and
  /// ShareReceiver still picks the share up the next time the app comes to the
  /// foreground.
  private func openHostApp(completion: @escaping (Bool) -> Void) {
    guard let url = URL(string: "employeeos://share") else { return completion(false) }
    let selector = NSSelectorFromString("openURL:options:completionHandler:")

    var responder: UIResponder? = self
    while let current = responder {
      if let app = current as? UIApplication, app.responds(to: selector) {
        typealias OpenURL =
          @convention(c) (
            NSObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?
          ) -> Void
        let open = unsafeBitCast(app.method(for: selector), to: OpenURL.self)
        open(app, selector, url as NSURL, NSDictionary()) { success in
          DispatchQueue.main.async { completion(success) }
        }
        return
      }
      responder = current.next
    }
    completion(false)
  }

  // MARK: - Helpers

  private static func removeOtherShares(in container: URL, keeping current: URL) {
    let sharedRoot = container.appendingPathComponent("shared", isDirectory: true)
    let entries = (try? FileManager.default.contentsOfDirectory(
      at: sharedRoot, includingPropertiesForKeys: nil)) ?? []
    for entry in entries where entry.lastPathComponent != current.lastPathComponent {
      try? FileManager.default.removeItem(at: entry)
    }
  }

  /// Makes a safe file name and makes sure it has an extension (so the app can
  /// guess the MIME type from it, like on Android).
  static func fileName(suggested: String, type: UTType) -> String {
    var name = sanitize(suggested)
    if (name as NSString).pathExtension.isEmpty, let ext = type.preferredFilenameExtension {
      name += ".\(ext)"
    }
    return name
  }

  /// Strips path separators, control characters and leading dots, and caps the length.
  static func sanitize(_ raw: String) -> String {
    let unsafe = CharacterSet(charactersIn: "/\\:*?\"<>|%")
      .union(.controlCharacters).union(.newlines)
    var name = raw.components(separatedBy: unsafe).joined(separator: "_")
      .trimmingCharacters(in: .whitespaces)
    while name.hasPrefix(".") { name.removeFirst() }

    let ext = (name as NSString).pathExtension
    let stem = (name as NSString).deletingPathExtension
    if name.count > 120 {
      name = ext.isEmpty || ext.count > 10
        ? String(name.prefix(120)) : String(stem.prefix(110)) + "." + ext
    }
    return name.isEmpty ? "file" : name
  }

  /// "report.pdf" -> "report (2).pdf" if the name is already taken in `dir`.
  static func uniqueName(_ name: String, in dir: URL) -> String {
    let stem = (name as NSString).deletingPathExtension
    let ext = (name as NSString).pathExtension
    var candidate = name
    var counter = 2
    while FileManager.default.fileExists(atPath: dir.appendingPathComponent(candidate).path) {
      candidate = ext.isEmpty ? "\(stem) (\(counter))" : "\(stem) (\(counter)).\(ext)"
      counter += 1
    }
    return candidate
  }

  // MARK: - UI

  private func buildUI() {
    view.backgroundColor = .systemBackground

    statusLabel.text = "Preparing…"
    statusLabel.textAlignment = .center
    statusLabel.numberOfLines = 0
    statusLabel.font = .preferredFont(forTextStyle: .body)

    spinner.startAnimating()

    doneButton.setTitle("Done", for: .normal)
    doneButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    doneButton.isHidden = true
    doneButton.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)

    let stack = UIStackView(arrangedSubviews: [spinner, statusLabel, doneButton])
    stack.axis = .vertical
    stack.spacing = 16
    stack.alignment = .center
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
    ])
  }

  private func showMessage(_ message: String) {
    DispatchQueue.main.async {
      self.spinner.stopAnimating()
      self.spinner.isHidden = true
      self.statusLabel.text = message
      self.doneButton.isHidden = false
    }
  }

  @objc private func doneTapped() {
    extensionContext?.completeRequest(returningItems: nil)
  }
}
