import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

const _localOnly = bool.fromEnvironment('HUDA_IPHONE_LAB_LOCAL_ONLY');

@visibleForTesting
bool iPhoneLabNetworkEnabledForPlatform({required bool isIOS}) =>
    _localOnly && isIOS;

bool get iPhoneLabNetworkEnabled =>
    !kIsWeb && iPhoneLabNetworkEnabledForPlatform(isIOS: Platform.isIOS);

/// Installs the lab transport for this Dart isolate before clients are created.
void installIPhoneLabNetworkGuard() {
  if (iPhoneLabNetworkEnabled) HttpOverrides.global = IPhoneLabHttpOverrides();
}

@visibleForTesting
final class IPhoneLabHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _DeniedHttpClient();

  @override
  String findProxyFromEnvironment(Uri url, Map<String, String>? environment) =>
      'DIRECT';
}

// No request reaches a transport or invokes a proxy or socket callback.
final class _DeniedHttpClient implements HttpClient {
  static Future<HttpClientRequest> _deny() => Future.error(
    const SocketException('Network disabled in the local-only iPhone lab'),
  );

  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) => _deny();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) => _deny();
  @override
  Future<HttpClientRequest> get(String host, int port, String path) => _deny();
  @override
  Future<HttpClientRequest> getUrl(Uri url) => _deny();
  @override
  Future<HttpClientRequest> post(String host, int port, String path) => _deny();
  @override
  Future<HttpClientRequest> postUrl(Uri url) => _deny();
  @override
  Future<HttpClientRequest> put(String host, int port, String path) => _deny();
  @override
  Future<HttpClientRequest> putUrl(Uri url) => _deny();
  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      _deny();
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => _deny();
  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      _deny();
  @override
  Future<HttpClientRequest> patchUrl(Uri url) => _deny();
  @override
  Future<HttpClientRequest> head(String host, int port, String path) => _deny();
  @override
  Future<HttpClientRequest> headUrl(Uri url) => _deny();

  @override
  set authenticate(Future<bool> Function(Uri, String, String?)? callback) {}
  @override
  set authenticateProxy(
    Future<bool> Function(String, int, String, String?)? callback,
  ) {}
  @override
  set badCertificateCallback(
    bool Function(X509Certificate, String, int)? callback,
  ) {}
  @override
  set connectionFactory(
    Future<ConnectionTask<Socket>> Function(Uri, String?, int?)? factory,
  ) {}
  @override
  set findProxy(String Function(Uri)? findProxy) {}
  @override
  set keyLog(Function(String)? callback) {}
  @override
  void addCredentials(
    Uri url,
    String realm,
    HttpClientCredentials credentials,
  ) {}
  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) {}
  @override
  void close({bool force = false}) {}
}
