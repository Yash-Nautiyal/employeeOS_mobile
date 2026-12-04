# iOS — "Share into EmployeeOS" (Share Extension)

How iOS share receiving works, what each Swift file does, and the steps you must do
by hand in Xcode and the Apple Developer portal before it works on a real device.

The Dart side (`lib/core/share/`, ShareCubit) and Android use the same contract:

| Channel | Name | What |
|---|---|---|
| MethodChannel | `employeeos/share/methods` | `getInitialShare` → payload or `null` (cleared after one read) |
| EventChannel | `employeeos/share/events` | pushes payloads while the app is running |

Payload: `{"files": [{"path", "name", "mime", "size"}], "text": String?}`.
`path` is an absolute path in the app's Caches dir: `<Caches>/shared/<uuid>/<name>`.

---

## 1. How it works

```
Photos / Files / Safari ──share──▶ ShareExtension (separate process, ~120 MB RAM cap)
                                     │ 1. copy items → AppGroup/shared/<uuid>/
                                     │ 2. write AppGroup/pending_share.json
                                     │ 3. open employeeos://share
                                     ▼
                                   Runner app (ShareReceiver.swift)
                                     │ 4. read + delete pending_share.json
                                     │ 5. move files → Caches/shared/<uuid>/
                                     ▼
                                   Dart: getInitialShare / events stream
```

Why two processes? A Share Extension is a mini-app that iOS runs *inside the app you
are sharing from*. It has a hard memory cap (~120 MB), so it cannot start Flutter.
It only copies files and hands over to the main app.

How do they share files? Two apps (the app and its extension count as two) cannot
read each other's sandbox. An **App Group** (`group.com.yashnautiyal.employeeos`) is
a shared folder both may use. Both targets must list it in their entitlements, and
Apple must know about it (portal steps below).

## 2. Files

| File | What it does |
|---|---|
| `ios/ShareExtension/ShareViewController.swift` | Extension entry point. Reads the shared items, copies them, writes the JSON, opens the app. |
| `ios/ShareExtension/Info.plist` | Declares the extension (`com.apple.share-services`) and the activation rule: images, movies, files, web URLs, text; max 10 items. |
| `ios/ShareExtension/ShareExtension.entitlements` | App Group for the extension. |
| `ios/ShareExtension/ShareExtension.xcconfig` | Pulls `FLUTTER_BUILD_NAME/NUMBER` so the extension version matches the app (App Store rejects a mismatch). |
| `ios/Runner/ShareReceiver.swift` | In the app. Picks up the JSON, moves files to Caches, serves the two channels. |
| `ios/Runner/Runner.entitlements` | App Group for the app. |
| `ios/Runner/AppDelegate.swift` | Registers `ShareReceiver`. |
| `ios/Runner/Info.plist` | Registers the `employeeos://` URL scheme. |

### Swift notes for `ShareViewController`

- `extensionContext.inputItems` → `NSExtensionItem` → `attachments: [NSItemProvider]`.
  An `NSItemProvider` is a promise of data in one or more types (UTIs such as
  `public.jpeg`, `com.adobe.pdf`, `public.url`).
- Decision per provider:
  - web URL (not a file) → appended to `text`
  - plain text (not a file) → appended to `text`
  - anything else → `loadFileRepresentation`, which gives a **temporary file on
    disk**. We copy it with `FileManager.copyItem`, so a 25 MB video never sits in
    RAM. The temp file is deleted when the callback returns, so the copy is
    synchronous inside the callback.
  - image apps that only offer an in-memory `UIImage` → saved as PNG.
- Files over **25 MB are skipped**. If nothing is left, the user sees a message.
- Names are sanitized (no `/ \ : * ? " < > | %`, control chars, leading dots; max
  120 chars) and made unique (`report (2).pdf`). Missing extensions are added
  from the type, and `mime` is guessed from the extension (falls back to the type,
  then `application/octet-stream`).
- Callbacks arrive on background queues, so results go into dictionaries guarded
  by an `NSLock`, keyed by index to keep the original order. A `DispatchGroup`
  says when all are done.
- `pending_share.json` is written with `.atomic`, so the app never reads half a file.
  A newer share replaces an older one the app never picked up.

### Opening the app — unofficial

Apple gives share extensions **no** API to open their containing app. The code walks
the responder chain to the `UIApplication` object and calls
`openURL:options:completionHandler:` through the Objective-C runtime. Many apps ship
this, but:

- Apple can break it in any iOS release.
- App Review may ask about it.

If it fails, the extension shows **"Open EmployeeOS to finish sharing."** The share is
not lost: `ShareReceiver` also checks for `pending_share.json` whenever the app comes
to the foreground or starts.

### Swift notes for `ShareReceiver`

- It is registered like a Flutter plugin (`FlutterPlugin`) so it gets both the
  app-delegate callbacks (`application(_:open:options:)`) and the UIScene callbacks
  (`scene(_:openURLContexts:)`). Flutter 3.38+ migrates apps to UIScene, where the
  app-delegate URL callback is no longer called.
- `consumePendingShare()` runs on start, on `employeeos://share`, and on every
  return to the foreground. It deletes the JSON **first**, so a share is delivered
  at most once, even if the app was killed earlier.
- Not signed in? Native code does not care. It delivers; Dart decides.
- If Dart is listening on the event channel, the payload is pushed. Otherwise it is
  kept until `getInitialShare` (or the next `listen`) takes it.
- Old `Caches/shared/<uuid>/` folders are not deleted by native code. iOS may purge
  Caches when space is low; Dart can delete a folder after the share is sent.

---

## 3. What you must do by hand

The simulator build works without any of this. A real device needs it.

### A. Apple Developer portal (https://developer.apple.com/account)

1. **Certificates, Identifiers & Profiles → Identifiers → +** → **App Groups** →
   Continue. Description `EmployeeOS`, identifier `group.com.yashnautiyal.employeeos`
   → Register.
2. **Identifiers** → open `com.yashnautiyal.employeeos` → tick **App Groups** →
   **Configure** → select `group.com.yashnautiyal.employeeos` → Continue → Save.
3. **Identifiers → +** → **App IDs** → **App** → Continue. Description
   `EmployeeOS Share Extension`, Bundle ID (explicit)
   `com.yashnautiyal.employeeos.ShareExtension`. Tick **App Groups** → Configure →
   select the same group → Continue → Register.

   With Xcode "Automatically manage signing", Xcode can do steps 1–3 for you when you
   add the capability in step B. Check the portal afterwards anyway.

### B. Xcode (open `ios/Runner.xcworkspace`, not the `.xcodeproj`)

1. Select the **Runner** project in the navigator → **TARGETS → Runner** →
   **Signing & Capabilities**:
   - Team: your team. "Automatically manage signing": on.
   - You should see **App Groups** with `group.com.yashnautiyal.employeeos` ticked
     (from `Runner.entitlements`). If it is red, click the refresh button next to it.
2. **TARGETS → ShareExtension** → **Signing & Capabilities**:
   - Same Team, automatic signing on.
   - Bundle Identifier: `com.yashnautiyal.employeeos.ShareExtension`.
   - **App Groups** → tick `group.com.yashnautiyal.employeeos`.
3. **TARGETS → Runner → Build Phases**: **Embed Foundation Extensions** must stay
   **above** **Thin Binary**. If Xcode ever reports
   `Cycle inside Runner; building could produce unreliable results`, drag it back
   above **Thin Binary**.
4. Run on the device: pick the **Runner** scheme, your iPhone, ⌘R.

### C. Test it

1. Open Photos → pick 1–3 photos → Share → scroll the app row → **More** → enable
   **EmployeeOS** (first time only) → tap it.
2. EmployeeOS should open and show the "Send to" sheet.
3. Also try: a PDF from Files, a link from Safari, text from Notes, a > 25 MB video
   (should be skipped), sharing while the app is closed (killed) and while it is
   open in the background.
4. To debug the extension: in Xcode choose the **ShareExtension** scheme → Run →
   pick **Photos** as the app to run. Breakpoints in `ShareViewController.swift`
   then work.

### D. Merging with the Flutter UIScene migration

Newer Flutter (`flutter build` on 3.38+) rewrites `AppDelegate.swift` to use
`FlutterImplicitEngineDelegate` and adds a `UIApplicationSceneManifest` to
`Info.plist`. When that happens, register `ShareReceiver` inside
`didInitializeImplicitFlutterEngine` instead of `didFinishLaunching`:

```swift
func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
  GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShareReceiver") {
    ShareReceiver.register(with: registrar)
  }
}
```

`ShareReceiver` already handles both lifecycles. This combination was built and
tested on the iOS 26.5 simulator: sharing a Safari link opened EmployeeOS and the
JSON was consumed.

### E. App Store

- The extension needs its own provisioning profile (automatic signing makes it).
- `CFBundleShortVersionString` / `CFBundleVersion` of the extension come from
  `pubspec.yaml` via `ShareExtension.xcconfig`, so they always match the app.
