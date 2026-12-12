import 'dart:js_interop';

@JS('window.open')
external JSAny? _windowOpen(String url, String target, String features);

Future<bool> openUrlInNewTab(String url) async {
  final opened = _windowOpen(url, '_blank', 'noopener,noreferrer');
  return opened != null;
}
