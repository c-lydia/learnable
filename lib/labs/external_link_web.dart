import 'package:web/web.dart' as web;

bool openLabSite(String url) {
  web.window.open(url, '_blank', 'noopener,noreferrer');
  return true;
}
