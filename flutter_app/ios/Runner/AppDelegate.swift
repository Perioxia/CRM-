import AudioToolbox
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var ringTimer: Timer?
  private var callChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "perioxia/call",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "startRinging":
        self?.startRinging()
      case "stopRinging":
        self?.stopRinging()
      case "startCall", "endCall":
        // The audio background mode already keeps a call running.
        break
      case "openSettings":
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url)
        }
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
    callChannel = channel
  }

  /// An alert with vibration, repeated; the ring switch is respected.
  private func startRinging() {
    stopRinging()
    let ring = { AudioServicesPlayAlertSound(SystemSoundID(1007)) }
    ring()
    ringTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in ring() }
  }

  private func stopRinging() {
    ringTimer?.invalidate()
    ringTimer = nil
  }
}
