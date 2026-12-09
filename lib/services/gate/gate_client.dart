import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../account/account_service.dart';
import '../realtime/presence_keys.dart';

/// Where the account's synced copy, its servers and its devices are kept:
/// Termphin's own server, beside live status. Overridable at build time.
const kGateUrl = String.fromEnvironment('TERMPHIN_GATE_URL');

/// The base every gate path hangs off: [kGateUrl], or the live status
/// server's address with `/v1/gate`.
Uri gateBaseUrl([String gate = kGateUrl, String presence = kPresenceUrl]) {
  if (gate.isNotEmpty) return Uri.parse(gate);
  final url = Uri.parse(presence);
  final prefix = url.path.endsWith('/')
      ? url.path.substring(0, url.path.length - 1)
      : url.path;
  return url.replace(
    scheme: url.scheme == 'ws'
        ? 'http'
        : (url.scheme == 'wss' ? 'https' : url.scheme),
    path: '$prefix/v1/gate',
  );
}

/// Why a call to the gate did not succeed.
enum GateFailure {
  /// Nobody is signed in.
  signedOut,

  /// The account's token was refused.
  unauthorized,

  /// What was asked needs Pro.
  notPro,
  notFound,
  exists,
  invalid,

  /// The account asked too often; try again later.
  limited,

  /// The account holds as much as it may.
  overQuota,

  /// This version of the app is too old for the server.
  updateRequired,

  /// The server could not be reached, or could not answer now.
  network,
}

class GateException implements Exception {
  const GateException(this.failure);

  final GateFailure failure;

  @override
  String toString() => 'GateException(${failure.name})';
}

/// What the server answered: its status and the decoded JSON body.
typedef GateAnswer = ({int status, Object? body});

/// Sends one request; [token] is the account's ID token, [version] this
/// app's version.
typedef GateSend =
    Future<GateAnswer> Function(
      String method,
      Uri url, {
      Object? body,
      required String token,
      required String version,
    });

/// The account's data on Termphin's server: synced records, servers,
/// devices and notification settings, reached with the account's own token.
/// Every account is limited in what it may ask, so nothing here polls.
class GateClient {
  GateClient({
    GateSend? send,
    Future<String?> Function({bool force})? token,
    Future<String> Function()? version,
    Uri? base,
  }) : _send = send ?? _httpSend,
       _token = token ?? _accountToken,
       _version = version ?? _appVersion,
       _base = base ?? gateBaseUrl();

  static final instance = GateClient();

  final GateSend _send;
  final Future<String?> Function({bool force}) _token;
  final Future<String> Function() _version;
  final Uri _base;

  /// Set once the server said this version is too old, for a notice that
  /// asks to update.
  final updateRequired = ValueNotifier<bool>(false);

  static Future<String?> _accountToken({bool force = false}) async =>
      (await AccountService.instance.idToken(force: force))?.token;

  static String? _cachedVersion;

  static Future<String> _appVersion() async =>
      _cachedVersion ??= (await PackageInfo.fromPlatform()).version;

  /// Calls [path] below the gate with [method], sending [body] as JSON.
  /// Answers the decoded body of a success; throws [GateException] for
  /// anything else. A refused token is fetched afresh and tried once more.
  Future<Object?> call(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final url = _base.replace(
      path: '${_base.path}$path',
      queryParameters: query == null || query.isEmpty ? null : query,
    );
    final String version;
    try {
      version = await _version();
    } on Object {
      throw const GateException(GateFailure.network);
    }
    var answer = await _attempt(method, url, body, version, force: false);
    if (answer.status == HttpStatus.unauthorized) {
      answer = await _attempt(method, url, body, version, force: true);
    }
    if (answer.status >= 200 && answer.status < 300) return answer.body;
    final failure = failureOf(answer.status);
    if (failure == GateFailure.updateRequired) updateRequired.value = true;
    throw GateException(failure);
  }

  Future<GateAnswer> _attempt(
    String method,
    Uri url,
    Object? body,
    String version, {
    required bool force,
  }) async {
    final String? token;
    try {
      token = await _token(force: force);
    } on Object {
      throw const GateException(GateFailure.network);
    }
    if (token == null) throw const GateException(GateFailure.signedOut);
    try {
      return await _send(
        method,
        url,
        body: body,
        token: token,
        version: version,
      );
    } on IOException {
      throw const GateException(GateFailure.network);
    } on TimeoutException {
      throw const GateException(GateFailure.network);
    } on FormatException {
      throw const GateException(GateFailure.network);
    }
  }

  /// What an answer's [status] means.
  static GateFailure failureOf(int status) => switch (status) {
    401 => GateFailure.unauthorized,
    402 => GateFailure.notPro,
    404 => GateFailure.notFound,
    409 => GateFailure.exists,
    400 => GateFailure.invalid,
    429 => GateFailure.limited,
    413 => GateFailure.overQuota,
    426 => GateFailure.updateRequired,
    _ => GateFailure.network,
  };

  static Future<GateAnswer> _httpSend(
    String method,
    Uri url, {
    Object? body,
    required String token,
    required String version,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = 'Termphin';
    try {
      final request = await client
          .openUrl(method, url)
          .timeout(const Duration(seconds: 15));
      request.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
        ..set('Termphin-Version', version);
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 60));
      Object? decoded;
      if (text.isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } on FormatException {
          decoded = null;
        }
      }
      return (status: response.statusCode, body: decoded);
    } finally {
      client.close();
    }
  }
}

/// One change the server announced: what to read again, and for synced
/// records the cursor after the change.
typedef GateChange = ({String scope, String? cursor});

/// The server's announcements of changes to the account's data, which
/// arrive over the live status connection: the only way another device's
/// change reaches this one while it is open, since nothing polls.
class GateSignals {
  GateSignals._();

  /// A separate channel, so a test hears only what it sends.
  @visibleForTesting
  GateSignals.forTesting();

  static final instance = GateSignals._();

  final _changes = StreamController<GateChange>.broadcast();

  Stream<GateChange> get changes => _changes.stream;

  /// Takes a `changed` message off the live status connection.
  void receive(Map<Object?, Object?> message) {
    final scope = message['scope'];
    final cursor = message['cursor'];
    if (scope is! String) return;
    _changes.add((scope: scope, cursor: cursor is String ? cursor : null));
  }

  /// Announces a change made on this device, for its own lists.
  void local(String scope) => _changes.add((scope: scope, cursor: null));

  /// Announces every scope as changed: the connection was down, and whatever
  /// the server announced meanwhile is gone, so everything is read again.
  void reconnected() {
    for (final scope in const [
      GateScope.sync,
      GateScope.servers,
      GateScope.devices,
    ]) {
      _changes.add((scope: scope, cursor: null));
    }
  }
}

/// The scopes the server announces.
abstract final class GateScope {
  static const sync = 'sync';
  static const servers = 'servers';
  static const devices = 'devices';
}

/// A list read with [read] when listened to, and again whenever [changes]
/// announces [scope]. Reads never overlap: one asked for during another
/// runs once it ends.
Stream<T> gateList<T>(
  Future<T> Function() read,
  Stream<GateChange> changes,
  String scope,
) {
  // ignore: close_sinks
  late final StreamController<T> controller;
  StreamSubscription<GateChange>? subscription;
  var reading = false;
  var again = false;
  Future<void> refresh() async {
    if (reading) {
      again = true;
      return;
    }
    reading = true;
    do {
      again = false;
      try {
        final value = await read();
        if (!controller.isClosed) controller.add(value);
      } on Object catch (error) {
        if (!controller.isClosed) controller.addError(error);
      }
    } while (again && !controller.isClosed);
    reading = false;
  }

  controller = StreamController<T>(
    onListen: () {
      unawaited(refresh());
      subscription = changes
          .where((change) => change.scope == scope)
          .listen((_) => unawaited(refresh()));
    },
    onCancel: () async => subscription?.cancel(),
  );
  return controller.stream;
}
