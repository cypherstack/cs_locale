import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

/// Tells the Dart side when the system announces that the current locale
/// changed, which it also does for a new number format.
///
/// The Dart side reads the settings itself, through dart:ffi. It can't
/// follow the notification that way: a callback into Dart outlives a
/// restarted isolate and ends the app when it is called. This object lives
/// and dies with the engine instead.
public class CsLocalePlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private var observer: NSObjectProtocol?

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
      let messenger = registrar.messenger()
    #else
      let messenger = registrar.messenger
    #endif
    let channel = FlutterMethodChannel(name: "cs_locale", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(CsLocalePlugin(channel: channel), channel: channel)
  }

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  deinit {
    unwatch()
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "watch":
      watch()
      result(nil)
    case "unwatch":
      unwatch()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func watch() {
    guard observer == nil else { return }
    // Flutter's own locale event can't stand in: it stays silent while the
    // list of languages is unchanged.
    observer = NotificationCenter.default.addObserver(
      forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.channel.invokeMethod("changed", arguments: nil)
    }
  }

  private func unwatch() {
    if let observer {
      NotificationCenter.default.removeObserver(observer)
    }
    observer = nil
  }
}
