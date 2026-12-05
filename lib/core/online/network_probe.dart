import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';

/// Test-build diagnostic: talks to the same Google servers the Firebase SDKs
/// use, but over plain HTTPS from Dart, and reports what came back and how
/// long it took.
///
/// Why it exists: on one phone (OnePlus Nord 6, Android 16) anonymous sign-in
/// reached Google — the accounts appeared server-side — yet the SDK call never
/// completed. If these raw requests answer promptly the network is fine and
/// the SDK is what's stuck; if they hang too, the network is losing replies.
///
/// Any HTTP status counts as reaching the server — a 400/401/403 still proves
/// the round trip works. Only a timeout or socket error means it didn't.
class NetworkProbe {
  static const _timeout = Duration(seconds: 15);

  /// One line per check, e.g. `sign-in API: HTTP 200 in 412 ms`.
  static Future<List<String>> run() async {
    final options = Firebase.app().options;
    final dbHost = Uri.parse(options.databaseURL ?? '').host;
    const authHost = 'identitytoolkit.googleapis.com';

    final lines = <String>[
      await _dns(authHost),
      if (dbHost.isNotEmpty) await _dns(dbHost),
      await _request(
        'sign-in API',
        'POST',
        Uri.https(authHost, '/v1/accounts:signUp', {'key': options.apiKey}),
        body: '{"returnSecureToken":true}',
      ),
      if (dbHost.isNotEmpty)
        await _request(
          'database (REST)',
          'GET',
          Uri.https(dbHost, '/.json', {'shallow': 'true'}),
        ),
    ];
    return lines;
  }

  static Future<String> _dns(String host) async {
    final watch = Stopwatch()..start();
    try {
      final addresses = await InternetAddress.lookup(host).timeout(_timeout);
      final v4 = addresses.where((a) => a.type == InternetAddressType.IPv4);
      final v6 = addresses.where((a) => a.type == InternetAddressType.IPv6);
      return 'DNS ${_short(host)}: ${v4.length} IPv4, ${v6.length} IPv6 '
          '(${v4.isNotEmpty ? v4.first.address : v6.first.address}) '
          'in ${watch.elapsedMilliseconds} ms';
    } on TimeoutException {
      return 'DNS ${_short(host)}: NO ANSWER in ${_timeout.inSeconds}s';
    } catch (e) {
      return 'DNS ${_short(host)}: FAILED $e';
    }
  }

  static Future<String> _request(String label, String method, Uri uri,
      {String? body}) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    final watch = Stopwatch()..start();
    var stage = 'connecting';
    try {
      return await () async {
        final request = await client.openUrl(method, uri);
        stage = 'waiting for reply';
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.write(body);
        }
        final response = await request.close();
        final connected = watch.elapsedMilliseconds;
        stage = 'reading reply';
        final text = await response.transform(utf8.decoder).join();
        final snippet = text.replaceAll(RegExp(r'\s+'), ' ');
        return '$label: HTTP ${response.statusCode} in $connected ms, '
            'body ${text.length} B in ${watch.elapsedMilliseconds} ms'
            '${response.statusCode >= 400 ? ' — ${snippet.substring(0, snippet.length.clamp(0, 80))}' : ''}';
      }()
          .timeout(_timeout);
    } on TimeoutException {
      return '$label: STUCK $stage after ${_timeout.inSeconds}s';
    } catch (e) {
      return '$label: FAILED while $stage — $e';
    } finally {
      client.close(force: true);
    }
  }

  static String _short(String host) => host.split('.').first;
}
