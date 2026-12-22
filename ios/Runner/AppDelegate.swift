import UIKit
import Flutter
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey(
      Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String ?? "")
    GeneratedPluginRegistrant.register(with: self)
    if let messenger = registrar(forPlugin: "AppLanguage")?.messenger() {
      registerLanguageChannel(messenger)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Google Maps labels follow the language iOS started the app in, so a
  /// change shows after a restart.
  private func registerLanguageChannel(_ messenger: FlutterBinaryMessenger) {
    let launchLanguage = Bundle.main.preferredLocalizations.first
    FlutterMethodChannel(name: "memo_places/language", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "set", let language = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        if Bundle.main.preferredLocalizations.first != language || launchLanguage != language {
          UserDefaults.standard.set([language], forKey: "AppleLanguages")
        }
        result(launchLanguage != language)
      }
  }
}
