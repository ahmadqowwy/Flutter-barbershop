import 'dart:js_interop';

@JS('window.localStorage')
external _BrowserStorage? get _localStorage;

@JS('window.sessionStorage')
external _BrowserStorage? get _sessionStorage;

extension type _BrowserStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

String? readLocalStorage(String key) {
  try {
    return _localStorage?.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeLocalStorage(String key, String value) {
  try {
    _localStorage?.setItem(key, value);
  } catch (_) {}
}

void removeLocalStorage(String key) {
  try {
    _localStorage?.removeItem(key);
  } catch (_) {}
}

String? readSessionStorage(String key) {
  try {
    return _sessionStorage?.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeSessionStorage(String key, String value) {
  try {
    _sessionStorage?.setItem(key, value);
  } catch (_) {}
}

void removeSessionStorage(String key) {
  try {
    _sessionStorage?.removeItem(key);
  } catch (_) {}
}
