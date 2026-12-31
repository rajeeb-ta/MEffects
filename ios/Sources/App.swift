import UIKit
import WebKit
import CoreMotion
import CryptoKit
import AVFoundation

@main class AppDelegate: UIResponder, UIApplicationDelegate {
  var window: UIWindow?
  func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    try? AVAudioSession.sharedInstance().setCategory(.playback)
    a.isIdleTimerDisabled = true
    window = UIWindow(frame: UIScreen.main.bounds)
    window?.rootViewController = Main()
    window?.makeKeyAndVisible()
    return true
  }
}

// Kept in the Keychain so the ID survives a reinstall
func deviceID() -> String {
  var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: "effect.device"]
  var out: AnyObject?
  var find = q; find[kSecReturnData as String] = true
  var raw = ""
  if SecItemCopyMatching(find as CFDictionary, &out) == errSecSuccess, let d = out as? Data {
    raw = String(decoding: d, as: UTF8.self)
  } else {
    raw = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
    q[kSecValueData as String] = Data(raw.utf8)
    SecItemAdd(q as CFDictionary, nil)
  }
  return String(SHA256.hash(data: Data("yeks-salt-v1:\(raw)".utf8)).map { String(format: "%02x", $0) }.joined().prefix(12))
}

class Main: UIViewController, WKScriptMessageHandler, WKUIDelegate {
  var web: WKWebView!
  let motion = CMMotionManager()
  override var prefersStatusBarHidden: Bool { true }
  override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

  override func viewDidLoad() {
    super.viewDidLoad()
    let c = WKWebViewConfiguration()
    c.mediaTypesRequiringUserActionForPlayback = []
    let js = "const post=m=>webkit.messageHandlers.n.postMessage(m);window.N={id:()=>'\(deviceID())',copy:s=>post(['copy',s]),exit:()=>post(['exit']),buzz:(ms,a)=>post(['buzz',a])};"
    c.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    c.userContentController.add(self, name: "n")
    web = WKWebView(frame: view.bounds, configuration: c)
    web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    web.scrollView.contentInsetAdjustmentBehavior = .never
    web.scrollView.isScrollEnabled = false
    web.uiDelegate = self
    view.addSubview(web)
    let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "assets")!
    web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    motion.accelerometerUpdateInterval = 0.02
    motion.startAccelerometerUpdates(to: .main) { [weak self] d, _ in
      guard let a = d?.acceleration else { return }
      // convert to Android units and signs
      self?.web.evaluateJavaScript("window.accel&&accel(\(-a.x * 9.81),\(-a.y * 9.81),\(-a.z * 9.81))")
    }
  }
  func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
    guard let b = m.body as? [Any], let cmd = b.first as? String else { return }
    if cmd == "copy", let s = b.last as? String { UIPasteboard.general.string = s }
    if cmd == "exit" { exit(0) }
    if cmd == "buzz", let a = b.last as? Double, a > 0 {
      UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: CGFloat(min(a / 255, 1)))
    }
  }
  func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping () -> Void) {
    let a = UIAlertController(title: nil, message: m, preferredStyle: .alert)
    a.addAction(UIAlertAction(title: "OK", style: .default) { _ in done() })
    present(a, animated: true)
  }
}
