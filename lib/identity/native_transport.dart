import 'package:http/http.dart' as http;

// Native PKCE and secure credential storage are a separate integration.
bool get supportsBrowserSignIn => false;
http.Client createHttpClient() => http.Client();

String? _previewMemory;
bool get previewPersists => false;
String? readPreview() => _previewMemory;
void writePreview(String value) => _previewMemory = value;
void openSignIn(Uri uri) =>
    throw UnsupportedError('Use the web app to sign in.');
