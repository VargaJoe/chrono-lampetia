// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

/// Prefs keys and defaults for the Android home-screen widget MVP.
///
/// Location keys are written by the app whenever GPS/manual coords resolve.
/// The widget update path never calls GPS — it only reads these caches.
class WidgetPrefsKeys {
  WidgetPrefsKeys._();

  /// Existing app key (main.dart) for the active skin id.
  static const selectedSkin = 'selectedSkin';

  /// Existing app key for saved location list (JSON strings).
  static const savedLocations = 'savedLocations';

  /// Last resolved latitude/longitude for the widget (no live GPS on tick).
  static const widgetLastLatitude = 'widgetLastLatitude';
  static const widgetLastLongitude = 'widgetLastLongitude';

  /// When true (default), draw scaled atmosphere still behind the clock.
  static const widgetShowAtmosphere = 'widgetShowAtmosphere';

  /// When true, skip atmosphere fill so bezel+hands sit on launcher wallpaper.
  /// Alias of "background off" from the Ada backlog compromise.
  static const widgetTransparentBackground = 'widgetTransparentBackground';

  /// 2×2 digital-in-bezel layout: `stacked` (default) or `inline` (`HH:mm`).
  static const widgetDigital2x2Layout = 'widgetDigital2x2Layout';

  static const layoutStacked = 'stacked';
  static const layoutInline = 'inline';

  /// home_widget image path keys (PNG files written by Dart renderer).
  static const imageKey2x2 = 'widget_image_2x2';
  static const imageKey2x2Digital = 'widget_image_2x2_digital';
  static const imageKey4x2 = 'widget_image_4x2';

  /// Default coords (Budapest-area) matching app simulation defaults.
  static const defaultLatitude = 47.66;
  static const defaultLongitude = 19.30;
}

/// Layout for the 2×2 digital-in-bezel widget.
enum WidgetDigital2x2Layout {
  stacked,
  inline;

  static WidgetDigital2x2Layout fromPrefs(String? raw) {
    if (raw == WidgetPrefsKeys.layoutInline) {
      return WidgetDigital2x2Layout.inline;
    }
    return WidgetDigital2x2Layout.stacked;
  }

  String get prefsValue => this == WidgetDigital2x2Layout.inline
      ? WidgetPrefsKeys.layoutInline
      : WidgetPrefsKeys.layoutStacked;
}
