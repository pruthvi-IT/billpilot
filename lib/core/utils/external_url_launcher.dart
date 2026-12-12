import 'external_url_launcher_stub.dart'
    if (dart.library.js_interop) 'external_url_launcher_web.dart'
    as impl;

abstract interface class ExternalUrlLauncher {
  bool isAllowedStripeUrl(String url);
  Future<bool> openInNewTab(String url);
}

class BrowserExternalUrlLauncher implements ExternalUrlLauncher {
  const BrowserExternalUrlLauncher();

  @override
  bool isAllowedStripeUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      return false;
    }
    final host = uri.host.toLowerCase();
    return host == 'stripe.com' || host.endsWith('.stripe.com');
  }

  @override
  Future<bool> openInNewTab(String url) async {
    if (!isAllowedStripeUrl(url)) {
      return false;
    }
    return impl.openUrlInNewTab(url);
  }
}
