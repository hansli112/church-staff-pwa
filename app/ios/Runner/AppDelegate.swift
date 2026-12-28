import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let original = OriginalFile()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MarthaSettings") {
      let settings = FlutterMethodChannel(name: "martha/settings", binaryMessenger: registrar.messenger())
      settings.setMethodCallHandler { call, result in
        switch call.method {
        case "notifications":
          // Notifications turned off: iOS does not ask again, so this app's
          // notification settings are the way back.
          let page: String
          if #available(iOS 16.0, *) {
            page = UIApplication.openNotificationSettingsURLString
          } else {
            page = UIApplication.openSettingsURLString
          }
          if let url = URL(string: page) { UIApplication.shared.open(url) }
          result(nil)
        case "badge":
          // What is unread in the 通知列表 (#89), on the app icon.
          let count = call.arguments as? Int ?? 0
          if #available(iOS 16.0, *) {
            UNUserNotificationCenter.current().setBadgeCount(count)
          } else {
            UIApplication.shared.applicationIconBadgeNumber = count
          }
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MarthaSharedImages") {
      // Images shared from another app (the share extension), for the
      // import page. Reading them takes a moment: one after the other, off
      // the main thread.
      let files = DispatchQueue(label: "martha.shared_images", qos: .userInitiated)
      let shared = FlutterMethodChannel(name: "martha/shared_images", binaryMessenger: registrar.messenger())
      shared.setMethodCallHandler { call, result in
        switch call.method {
        case "waiting":
          files.async {
            let found = SharedImages.waiting().map {
              var found: [String: Any] = [
                "at": $0.at, "extra": $0.extra, "unreadable": $0.unreadable,
                "images": $0.images.map { FlutterStandardTypedData(bytes: $0) },
              ]
              // Where it is, not what is in it: up to 20 MB.
              if let file = $0.file { found["file"] = ["path": file.path, "name": file.name] }
              return found
            }
            DispatchQueue.main.async { result(found) }
          }
        case "clear":
          let at = call.arguments as? Int
          files.async {
            SharedImages.clear(at)
            DispatchQueue.main.async { result(nil) }
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MarthaOriginalFile") {
      let channel = FlutterMethodChannel(name: "martha/original_file", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { [original] call, result in
        switch call.method {
        case "folder":
          result(OriginalFile.folder)
        case "open":
          let asked = call.arguments as? [String: Any]
          guard let path = asked?["path"] as? String, let title = asked?["title"] as? String else {
            result(FlutterError(code: "original_file", message: nil, details: nil))
            return
          }
          result(original.open(path: path, title: title))
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MarthaHomeWidget") {
      // What the home-screen widget is given to show (HomeWidgetData.swift).
      let files = DispatchQueue(label: "martha.home_widget", qos: .utility)
      let channel = FlutterMethodChannel(name: "martha/home_widget", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "shown":
          files.async {
            let shown = Result { String(decoding: try HomeWidgetStore.shown() ?? Data(), as: UTF8.self) }
            DispatchQueue.main.async {
              switch shown {
              case .success(let shown): result(shown)
              case .failure: result(FlutterError(code: "home_widget", message: nil, details: nil))
              }
            }
          }
        case "show":
          let data = Data((call.arguments as? String ?? "").utf8)
          files.async {
            let kept = Result { try HomeWidgetStore.show(data) }
            WidgetCenter.shared.reloadAllTimelines()
            DispatchQueue.main.async {
              switch kept {
              case .success: result(nil)
              case .failure: result(FlutterError(code: "home_widget", message: nil, details: nil))
              }
            }
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MarthaAppIcon") else { return }
    // Alternate app icons, for supporters and churches with their own. The
    // icons are bundled asset catalogs (AppIcon-Green, …), named in
    // ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES.
    let channel = FlutterMethodChannel(name: "martha/app_icon", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "current":
        let name = UIApplication.shared.alternateIconName
        result(name.map { String($0.dropFirst("AppIcon-".count)) })
      case "set":
        guard UIApplication.shared.supportsAlternateIcons else {
          result(FlutterError(code: "unsupported", message: nil, details: nil))
          return
        }
        let name = (call.arguments as? String).map { "AppIcon-\($0)" }
        UIApplication.shared.setAlternateIconName(name) { error in
          if let error = error {
            result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
          } else {
            result(nil)
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
