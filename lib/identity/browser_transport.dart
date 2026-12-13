import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

bool get supportsBrowserSignIn => true;
http.Client createHttpClient() => BrowserClient()..withCredentials = true;
void openSignIn(Uri uri) => web.window.location.assign(uri.toString());

String? _previewMemory;
bool _previewPersistent = true;
bool get previewPersists => _previewPersistent;
String? readPreview() {
  if (!_previewPersistent) return _previewMemory;
  try {
    return web.window.localStorage.getItem('learnable.frontend-preview.v1');
  } catch (_) {
    _previewPersistent = false;
    return _previewMemory;
  }
}

void writePreview(String value) {
  _previewMemory = value;
  if (!_previewPersistent) return;
  try {
    web.window.localStorage.setItem('learnable.frontend-preview.v1', value);
  } catch (_) {
    _previewPersistent = false;
  }
}
