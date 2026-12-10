import 'browser_platform.dart';

BrowserPlatform createBrowserPlatform() => _UnsupportedBrowser();

class _UnsupportedBrowser implements BrowserPlatform {
  Never get _unavailable =>
      throw UnsupportedError('Browser APIs are unavailable');
  @override
  Uri get currentUri => _unavailable;
  @override
  String? read(String key) => _unavailable;
  @override
  void write(String key, String value) => _unavailable;
  @override
  void remove(String key) => _unavailable;
  @override
  void navigate(Uri url) => _unavailable;
  @override
  void replace(Uri url) => _unavailable;
}
