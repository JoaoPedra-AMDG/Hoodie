import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

String? readToken() =>
    web.window.sessionStorage.getItem('seven_threads_session');
void writeToken(String? token) {
  if (token == null) {
    web.window.sessionStorage.removeItem('seven_threads_session');
  } else {
    web.window.sessionStorage.setItem('seven_threads_session', token);
  }
}

void saveFile(String name, String content, String mime) {
  final bytes = utf8.encode(content).toJS;
  final blob = web.Blob([bytes].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  final link =
      web.HTMLAnchorElement()
        ..href = url
        ..download = name;
  link.click();
  web.URL.revokeObjectURL(url);
}
