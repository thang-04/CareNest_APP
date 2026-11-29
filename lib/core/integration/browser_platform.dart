import 'browser_platform_stub.dart'
    if (dart.library.js_interop) 'browser_platform_web.dart'
    as platform;

abstract interface class BrowserPlatform {
  Uri get currentUri;
  String? read(String key);
  void write(String key, String value);
  void remove(String key);
  void navigate(Uri url);
  void replace(Uri url);
}

BrowserPlatform createBrowserPlatform() => platform.createBrowserPlatform();
