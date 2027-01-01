import AudioToolbox
import AVFoundation
import Flutter
import UIKit
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let widgetChannelName = "my.noorsolat/home_widget"
  private let audioChannelName = "my.noorsolat/audio_control"
  private let appGroupSuite = "group.my.noorsolat.mysolat"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()

    // 1. Saluran Widget Skrin Utama iOS (WidgetKit + UserDefaults App Group)
    let widgetChannel = FlutterMethodChannel(
      name: widgetChannelName,
      binaryMessenger: messenger
    )
    widgetChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      let defaults = UserDefaults(suiteName: self.appGroupSuite) ?? UserDefaults.standard

      switch call.method {
      case "updateWidgetData":
        if let args = call.arguments as? [String: Any] {
          for (key, value) in args {
            defaults.set(value, forKey: key)
          }
          defaults.synchronize()
          self.reloadIosWidgets()
          result(true)
        } else {
          result(false)
        }

      case "setWidgetStyle":
        if let args = call.arguments as? [String: Any] {
          if let mode = args["mode"] as? String {
            defaults.set(mode, forKey: "widget_theme_mode")
          }
          if let preset = args["colorPreset"] as? String {
            defaults.set(preset, forKey: "widget_color_preset")
          }
          defaults.synchronize()
          self.reloadIosWidgets()
        }
        result(true)

      case "isPinWidgetSupported":
        // Pada iOS, widget ditambah terus daripada skrin utama iPhone (tekan lama -> + -> MySolat)
        result(false)

      case "requestPinWidget":
        self.reloadIosWidgets()
        result(false)

      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 2. Saluran Kawalan Audio & Getaran Natif iOS (Kompas Kiblat & Mod Senyap)
    let audioChannel = FlutterMethodChannel(
      name: audioChannelName,
      binaryMessenger: messenger
    )
    audioChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "getAudioState":
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        let vol = Double(session.outputVolume)
        let ringerMode = vol <= 0.01 ? "silent" : "normal"
        result([
          "ringerMode": ringerMode,
          "notificationVolume": vol,
          "alarmVolume": vol,
          "mediaVolume": vol,
        ])

      case "setNotificationVolume", "setAzanVolume":
        // iOS mengawal paras bunyi sistem melalui butang fizikal / Pusat Kawalan
        result(true)

      case "vibrateOnce":
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.prepare()
        generator.impactOccurred()
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        result(true)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func reloadIosWidgets() {
    #if canImport(WidgetKit)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    #endif
  }
}
