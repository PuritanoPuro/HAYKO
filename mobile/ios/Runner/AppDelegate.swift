import UserNotifications
import Flutter
import UIKit
import Security
@preconcurrency import WatchConnectivity

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let watchRelay = AppleWatchBridge()
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    watchRelay.start(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

/// Il telefono inoltra i comandi al client Supabase autenticato in Dart.
/// L'ACK arriva all'orologio solo dopo la risposta del database.
private final class AppleWatchBridge: NSObject, WCSessionDelegate, @unchecked Sendable {
  private var channel: FlutterMethodChannel?
  private let keychainService = "com.example.calcettoMvp.apple-watch"

  func start(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "hayko/apple_watch", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      switch call.method {
      case "getToken":
        guard let userId = call.arguments as? String else { result(nil); return }
        result(self.readToken(for: userId))
      case "setToken":
        guard let args = call.arguments as? [String: String],
              let userId = args["userId"], let token = args["token"] else {
          result(FlutterError(code: "INVALID_TOKEN", message: nil, details: nil))
          return
        }
        result(self.saveToken(token, for: userId) ? nil :
          FlutterError(code: "KEYCHAIN_WRITE", message: nil, details: nil))
      case "publishSnapshot":
        guard WCSession.isSupported(), let snapshot = call.arguments as? [String: Any] else {
          result(nil); return
        }
        do {
          try WCSession.default.updateApplicationContext(["snapshot": snapshot])
          result(nil)
        } catch {
          result(FlutterError(code: "WATCH_CONTEXT", message: error.localizedDescription, details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    if WCSession.isSupported() {
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
  }

  private func tokenQuery(for userId: String) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword,
     kSecAttrService as String: keychainService,
     kSecAttrAccount as String: userId]
  }

  private func readToken(for userId: String) -> String? {
    var query = tokenQuery(for: userId)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
          let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  private func saveToken(_ token: String, for userId: String) -> Bool {
    guard let data = token.data(using: .utf8) else { return false }
    let query = tokenQuery(for: userId)
    SecItemDelete(query as CFDictionary)
    var item = query
    item[kSecValueData as String] = data
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
  }

  private func synchronize(_ request: [String: Any], reply: @escaping ([String: Any]) -> Void) {
    DispatchQueue.main.async { [weak self] in
      guard let channel = self?.channel else {
        reply(["result": ["status": "unavailable", "ackIds": []]])
        return
      }
      channel.invokeMethod("sync", arguments: request) { value in
        let response = value as? [String: Any] ?? ["status": "unavailable", "ackIds": []]
        reply(["result": response])
      }
    }
  }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
               error: Error?) {}

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) { session.activate() }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any],
               replyHandler: @escaping ([String: Any]) -> Void) {
    guard message["method"] as? String == "SYNC" else {
      replyHandler(["result": ["status": "unsupported", "ackIds": []]])
      return
    }
    synchronize(message, reply: replyHandler)
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
    guard let data = userInfo["haykoRequestData"] as? Data,
          let request = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          request["method"] as? String == "SYNC" else { return }
    synchronize(request) { response in
      session.transferUserInfo(response)
    }
  }
}
