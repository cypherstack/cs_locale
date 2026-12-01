#include "include/cs_locale/cs_locale_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "cs_locale_plugin.h"

void CsLocalePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  cs_locale::CsLocalePlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
