import AuthenticationServices
import Security
import Foundation
import UIKit
import WebKit
final class AnkiSyncViewController: UIViewController, WKScriptMessageHandler,
                                    UIDocumentPickerDelegate, WKNavigationDelegate, WKUIDelegate, ASWebAuthenticationPresentationContextProviding {
    private var webView: WKWebView!
    private struct PendingExport {
        let name: String
        let declaredSize: Int
        var bytes = Data()
    }
    private var pendingExports: [String: PendingExport] = [:]
    private var pendingExportPickerID: String?
    private var pendingExportTempURL: URL?
    private let maxFileBytes = 512 * 1024 * 1024
    private let chunkLength = 96 * 1024 // smaller messages keep WKWebView responsive
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 15/255, green: 23/255, blue: 42/255, alpha: 1)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore.default()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.userContentController.add(self, name: "AnkiNativeBridge")
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = view.backgroundColor
        // The web view fills the entire native screen. Safe-area padding is
        // applied by the iPhone HTML UI (viewport-fit=cover), not by reducing
        // the height of the web view and leaving large unused black margins.
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        let isIPhone = UIDevice.current.userInterfaceIdiom == .phone
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: isIPhone ? view.topAnchor : view.safeAreaLayoutGuide.topAnchor),
            webView.bottomAnchor.constraint(equalTo: isIPhone ? view.bottomAnchor : view.safeAreaLayoutGuide.bottomAnchor)
        ])
        recoveryPanel.axis = .vertical
        recoveryPanel.spacing = 14
        recoveryPanel.alignment = .center
        recoveryPanel.backgroundColor = view.backgroundColor
        recoveryPanel.layer.cornerRadius = 16
        recoveryPanel.isLayoutMarginsRelativeArrangement = true
        recoveryPanel.directionalLayoutMargins = .init(top: 18, leading: 16, bottom: 18, trailing: 16)
        recoveryPanel.translatesAutoresizingMaskIntoConstraints = false
        recoveryLabel.textColor = .white
        recoveryLabel.numberOfLines = 0
        recoveryLabel.textAlignment = .center
        retryButton.setTitle("Reopen AnkiSync", for: .normal)
        retryButton.setTitleColor(.white, for: .normal)
        retryButton.addTarget(self, action: #selector(retryInterface), for: .touchUpInside)
        recoveryPanel.addArrangedSubview(recoveryLabel)
        recoveryPanel.addArrangedSubview(retryButton)
        view.addSubview(recoveryPanel)
        NSLayoutConstraint.activate([
            recoveryPanel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            recoveryPanel.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            recoveryPanel.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, multiplier: 0.86)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(resumeInterface),
            name: UIApplication.didBecomeActiveNotification, object: nil)
        loadInterface()
    }

    private let recoveryPanel = UIStackView()
    private let recoveryLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private var loading: WKNavigation?
    private var needsRecovery = false
    private var lastRecovery: TimeInterval = -1000
    private var timeout: DispatchWorkItem?

    private func showRecovery(_ message: String, retry: Bool = true) {
        timeout?.cancel()
        recoveryLabel.text = message
        retryButton.isHidden = !retry
        recoveryPanel.isHidden = false
    }

    private func loadInterface() {
        needsRecovery = false
        showRecovery("Opening AnkiSync…", retry: false)
        loading = nil
        webView.stopLoading()
        do {
            let path = try runtimeHTMLURL()
            try bundledHTML().write(to: path, options: .atomic)
            loading = webView.loadFileURL(path, allowingReadAccessTo: path.deletingLastPathComponent())
            let wait = DispatchWorkItem { [weak self] in
                guard let self = self, !self.recoveryPanel.isHidden else { return }
                self.showRecovery("The screen is taking longer than expected. Check your connection or reopen the app.")
            }
            timeout = wait
            DispatchQueue.main.asyncAfter(deadline: .now() + 25, execute: wait)
        } catch {
            showRecovery("Unable to open AnkiSync. Please retry.")
        }
    }

    @objc private func retryInterface() {
        lastRecovery = ProcessInfo.processInfo.systemUptime
        loadInterface()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loading = nil
        pendingExports.removeAll()
        needsRecovery = true
        showRecovery("The study screen stopped. Reopening…", retry: false)
        resumeInterface()
    }

    @objc private func resumeInterface() {
        guard needsRecovery, UIApplication.shared.applicationState == .active else { return }
        needsRecovery = false
        if ProcessInfo.processInfo.systemUptime - lastRecovery < 60 {
            showRecovery("The study screen stopped again. Reopen when ready. Check your most recent changes.")
            return
        }
        retryInterface()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let current = loading, current === navigation else { return }
        timeout?.cancel()
        loading = nil
        recoveryPanel.isHidden = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard let current = loading, current === navigation else { return }
        loading = nil
        showRecovery("AnkiSync could not load. Check your connection and reopen.")
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFail: navigation, withError: error)
    }
    private var oauth37: ASWebAuthenticationSession?
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        return view.window ?? ASPresentationAnchor()
    }
    private func secureLogin37(_ id: String, _ obj: [String:Any]) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "AnkiSync") + ".Dropbox37",
            kSecAttrAccount as String: "personal"
        ]
        var status: OSStatus = errSecParam
        var output = "null"
        switch obj["operation"] as? String {
        case "read":
            var q = query
            q[kSecReturnData as String] = true
            var result: CFTypeRef?
            status = SecItemCopyMatching(q as CFDictionary, &result)
            if let data = result as? Data, let text = String(data: data, encoding: .utf8) { output = text }
            if status == errSecItemNotFound { status = errSecSuccess }
        case "write":
            guard let text = obj["value"] as? String, text.utf8.count < 12000 else { reply(id,error:"Invalid login data");return }
            let attrs: [String:Any] = [kSecValueData as String: Data(text.utf8),
                                       kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
            status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
            if status == errSecItemNotFound {
                status = SecItemAdd(query.merging(attrs) { _, new in new } as CFDictionary,nil)
            }
        case "delete":
            status = SecItemDelete(query as CFDictionary)
            if status == errSecItemNotFound { status = errSecSuccess }
        default: break
        }
        if status == errSecSuccess { reply(id,data:output) }
        else { reply(id,error:"Unable to access saved Dropbox sign-in. Try without Remember me.") }
    }
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "AnkiNativeBridge", message.frameInfo.isMainFrame,
              webView.url?.isFileURL == true,
              let obj = message.body as? [String: Any],
              let id = obj["id"] as? String,
              let action = obj["action"] as? String else { return }
        if action == "secure37" { secureLogin37(id,obj);return }
        if action == "openDropbox" || action == "authorize37" {
            guard let raw = obj["url"] as? String, let url = URL(string: raw),
                  url.scheme == "https", url.host == "www.dropbox.com",
                  url.path == "/oauth2/authorize", url.port == nil, url.user == nil, url.password == nil else {
                reply(id, error: "Invalid Dropbox authorization URL")
                return
            }
            if action == "authorize37" {
                guard oauth37 == nil else { reply(id,error:"Sign-in already open");return }
                let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "ankisync37") { [weak self] callback, _ in
                    DispatchQueue.main.async {
                        guard let self = self else { return }
                        self.oauth37 = nil
                        if let result = callback, result.scheme == "ankisync37", result.host == "oauth", result.path == "/finish" {
                            self.reply(id,data:result.absoluteString)
                        } else { self.reply(id,error:"Sign-in cancelled. You may also use a one-time code.") }
                    }
                }
                session.presentationContextProvider = self
                session.prefersEphemeralWebBrowserSession = (obj["ephemeral"] as? Bool) ?? true
                oauth37 = session
                if !session.start() { oauth37 = nil; reply(id,error:"Could not start sign-in.") }
                return
            }
            UIApplication.shared.open(url, options: [:]) { ok in
                if ok { self.reply(id, data: true) }
                else { self.reply(id, error: "Open Dropbox in Safari failed.") }
            }
            return
        }
        switch action {
        case "exportBegin":
            guard pendingExportPickerID == nil,
                  pendingExports.isEmpty,
                  let transferId = obj["transferId"] as? String,
                  !transferId.isEmpty,
                  let rawName = obj["filename"] as? String,
                  let size = obj["size"] as? Int,
                  (100...maxFileBytes).contains(size) else {
                reply(id, error: "An export is already open, or the package is invalid or too large.")
                return
            }
            let forbidden = CharacterSet(charactersIn: "/\\:").union(.controlCharacters)
            let cleaned = String(String.UnicodeScalarView(rawName.unicodeScalars.map {
                forbidden.contains($0) ? "_".unicodeScalars.first! : $0
            })).trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleaned.lowercased().hasSuffix(".apkg"),
                  cleaned.count <= 180, !cleaned.hasPrefix(".") else {
                reply(id, error: "Choose a valid .apkg filename.")
                return
            }
            pendingExports[transferId] = PendingExport(name: cleaned, declaredSize: size)
            reply(id, data: ["ready": true])
        case "exportChunk":
            guard let transferId = obj["transferId"] as? String,
                  let encoded = obj["data"] as? String,
                  let chunk = Data(base64Encoded: encoded),
                  chunk.count <= chunkLength * 2,
                  var transfer = pendingExports[transferId],
                  transfer.bytes.count + chunk.count <= transfer.declaredSize else {
                reply(id, error: "Invalid export chunk. No file was written.")
                return
            }
            transfer.bytes.append(chunk)
            pendingExports[transferId] = transfer
            reply(id, data: ["received": transfer.bytes.count])
        case "exportAbort":
            if let transferId = obj["transferId"] as? String {
                pendingExports.removeValue(forKey: transferId)
            }
            reply(id, data: ["aborted": true])
        case "exportCommit":
            guard pendingExportPickerID == nil,
                  let transferId = obj["transferId"] as? String,
                  let transfer = pendingExports.removeValue(forKey: transferId),
                  transfer.bytes.count == transfer.declaredSize else {
                reply(id, error: "Incomplete export; no file was saved.")
                return
            }
            do {
                // Unique temporary directory prevents a prior export from being
                // modified, and the Files provider controls final destination.
                let dir = FileManager.default.temporaryDirectory
                    .appendingPathComponent("AnkiSyncExports", isDirectory: true)
                    .appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let source = dir.appendingPathComponent(transfer.name, isDirectory: false)
                try transfer.bytes.write(to: source, options: .atomic)
                let picker = UIDocumentPickerViewController(forExporting: [source], asCopy: true)
                picker.delegate = self
                pendingExportPickerID = id
                pendingExportTempURL = source
                present(picker, animated: true)
            } catch {
                reply(id, error: "Could not prepare .apkg for Save to Files: " + error.localizedDescription)
            }
        default:
            reply(id, error: "Unsupported native action.")
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        // WebKit requires each JS dialog completion to be resolved.
        // If another modal is already active or the view is not visible,
        // presenting another alert may fail and leave the handler unresolved.
        guard isViewLoaded, view.window != nil, presentedViewController == nil else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: "AnkiSync", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        // WebKit requires each JS dialog completion to be resolved.
        // If another modal is already active or the view is not visible,
        // presenting another alert may fail and leave the handler unresolved.
        guard isViewLoaded, view.window != nil, presentedViewController == nil else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: "AnkiSync", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "Confirm", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        // WebKit requires each JS dialog completion to be resolved.
        // If another modal is already active or the view is not visible,
        // presenting another alert may fail and leave the handler unresolved.
        guard isViewLoaded, view.window != nil, presentedViewController == nil else {
            completionHandler(nil)
            return
        }
        let alert = UIAlertController(title: "AnkiSync", message: prompt, preferredStyle: .alert)
        alert.addTextField { field in field.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        present(alert, animated: true)
    }

    private func cleanupExportTempFile() {
        guard let source = pendingExportTempURL else { return }
        pendingExportTempURL = nil
        // Give iCloud/File Provider time to consume the exported copy.
        DispatchQueue.main.asyncAfter(deadline: .now() + 120) {
            try? FileManager.default.removeItem(at: source.deletingLastPathComponent())
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        if let id = pendingExportPickerID {
            pendingExportPickerID = nil
            cleanupExportTempFile()
            reply(id, error: "Save canceled. No file was exported.")
            return
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        if let id = pendingExportPickerID {
            pendingExportPickerID = nil
            cleanupExportTempFile()
            guard let url = urls.first else {
                reply(id, error: "No save destination was selected.")
                return
            }
            reply(id, data: ["saved": true, "filename": url.lastPathComponent])
            return
        }
    }
    private func runtimeHTMLURL() throws -> URL {
        let support = try FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = support.appendingPathComponent("AnkiSync-WebRuntime", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("AnkiSync.html")
    }

    private func bundledHTML() throws -> Data {
        guard let url = Bundle.main.url(forResource: "AnkiSync", withExtension: "html") else {
            throw NativeError("The bundled AnkiSync interface is missing.")
        }
        return try Data(contentsOf: url)
    }
    private func reply(_ id: String, data: Any) {
        deliver(["kind":"result","id":id,"ok":true,"data":data])
    }
    private func reply(_ id: String, error: String) {
        deliver(["kind":"result","id":id,"ok":false,"error":error])
    }
    private func deliver(_ object: [String: Any], then: (() -> Void)? = nil) {
        guard JSONSerialization.isValidJSONObject(object),
              let bytes = try? JSONSerialization.data(withJSONObject: object),
              let json = String(data: bytes, encoding: .utf8) else { return }
        webView.evaluateJavaScript("window.AnkiNative && window.AnkiNative.__deliver(\(json));") { _, error in
            if let error = error { NSLog("AnkiSync bridge error: %@", error.localizedDescription) }
            then?()
        }
    }
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "AnkiSync", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

private struct NativeError: LocalizedError {
    let message: String
    init(_ text: String) { message = text }
    var errorDescription: String? { message }
}
