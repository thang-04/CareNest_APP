import 'package:web/web.dart' as web;
import 'browser_platform.dart';

BrowserPlatform createBrowserPlatform() => _WebBrowser();

class _WebBrowser implements BrowserPlatform {
  // Router có thể thay URL trước khi MobileSession.restore() đọc callback.
  final Uri _initialUri = Uri.parse(web.window.location.href);
  @override
  Uri get currentUri => _initialUri;
  @override
  String? read(String key) => web.window.sessionStorage.getItem(key);
  @override
  void write(String key, String value) =>
      web.window.sessionStorage.setItem(key, value);
  @override
  void remove(String key) => web.window.sessionStorage.removeItem(key);
  @override
  void navigate(Uri url) => web.window.location.assign(url.toString());
  @override
  void replace(Uri url) =>
      web.window.history.replaceState(null, '', url.toString());
}
