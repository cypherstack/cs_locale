#ifndef FLUTTER_PLUGIN_CS_LOCALE_PLUGIN_H_
#define FLUTTER_PLUGIN_CS_LOCALE_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <memory>
#include <optional>

namespace cs_locale {

// Tells the Dart side when Windows announces changed regional settings,
// while the Dart side asks for that.
//
// It follows Flutter's plugin template and the documentation of
// WM_SETTINGCHANGE.
class CsLocalePlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows *registrar);

  CsLocalePlugin(
      flutter::PluginRegistrarWindows *registrar,
      std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel);

  virtual ~CsLocalePlugin();

  // Disallow copy and assign.
  CsLocalePlugin(const CsLocalePlugin&) = delete;
  CsLocalePlugin& operator=(const CsLocalePlugin&) = delete;

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue> &method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // Sees the messages sent to the app's top-level window, except one that a
  // plugin registered earlier answers itself.
  std::optional<LRESULT> HandleWindowProc(HWND hwnd,
                                          UINT message,
                                          WPARAM wparam,
                                          LPARAM lparam);

  // Owns this plugin, so it outlives it.
  flutter::PluginRegistrarWindows *registrar_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  int window_proc_id_ = 0;
  bool watching_ = false;
};

}  // namespace cs_locale

#endif  // FLUTTER_PLUGIN_CS_LOCALE_PLUGIN_H_
