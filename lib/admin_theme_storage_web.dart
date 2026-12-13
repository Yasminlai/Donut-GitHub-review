// The browser can disable storage (for example in a private window).
// In that case the theme still works for the current session.
// ignore: deprecated_member_use
import 'dart:html' as html;

bool loadDarkMode() {
  try {
    return html.window.localStorage['donut_admin_dark_mode'] == 'true';
  } catch (_) {
    return false;
  }
}

void saveDarkMode(bool value) {
  try {
    html.window.localStorage['donut_admin_dark_mode'] = value.toString();
  } catch (_) {
    // The selected mode remains active until the page is reloaded.
  }
}
