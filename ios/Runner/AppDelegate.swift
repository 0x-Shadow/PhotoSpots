import Flutter
import UIKit
import WidgetKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let reminders = FlutterMethodChannel(
      name: "photospot/light_reminders",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    reminders.setMethodCallHandler { call, result in
      let center = UNUserNotificationCenter.current()
      if call.method == "cancel", let id = call.arguments as? String {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        result(nil)
      } else if call.method == "schedule",
                let args = call.arguments as? [String: Any],
                let id = args["id"] as? String,
                let title = args["title"] as? String,
                let millis = args["time"] as? NSNumber {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          guard granted else { DispatchQueue.main.async { result(false) }; return }
          let delay = millis.doubleValue / 1000 - Date().timeIntervalSince1970
          guard delay > 0 else { DispatchQueue.main.async { result(false) }; return }
          let content = UNMutableNotificationContent()
          content.title = title
          content.body = "Your planned light window is approaching."
          content.sound = .default
          let request = UNNotificationRequest(identifier: id, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false))
          center.add(request) { error in DispatchQueue.main.async { result(error == nil) } }
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    let channel = FlutterMethodChannel(
      name: "photospot/light_widget",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "update", let snapshot = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      UserDefaults(suiteName: "group.com.photospot.photospot")?.set(snapshot, forKey: "lightSnapshot")
      WidgetCenter.shared.reloadTimelines(ofKind: "PhotoSpotLightWidget")
      result(nil)
    }
  }
}
