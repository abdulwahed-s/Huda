import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;

import 'atomic_file.dart';
import 'classify.dart';
import 'diagnostic_event.dart';
import 'health.dart';
import 'outbox.dart';
import 'pipeline_stats.dart';

typedef HttpClientFactory = HttpClient Function();

abstract class HeartbeatSource {
  Future<Heartbeat?> next();

  Future<void> resolve(Heartbeat heartbeat, HealthAnswer answer);
}

enum DeliveryState {
  saved,

  sending,

  sent,

  retryLater,

  rejected,
}

typedef DeliveryListener =
    void Function(Iterable<String> eventIds, DeliveryState state);

class SenderConfig {
  const SenderConfig({
    this.enabled = true,
    this.minSeverity,
    this.dropFingerprints = const [],
    this.heartbeat = true,
    required this.fetchedAt,
  });

  static const Duration ttl = Duration(hours: 24);

  final bool enabled;
  final String? minSeverity;
  final List<String> dropFingerprints;
  final bool heartbeat;
  final DateTime fetchedAt;

  bool isFresh(DateTime now) => now.difference(fetchedAt) < ttl;

  static SenderConfig? tryParse(Object? json, DateTime now) {
    if (json is! Map) return null;
    final drop = json['drop_fingerprints'];
    final min = json['min_severity'];
    return SenderConfig(
      enabled: json['enabled'] != false,
      minSeverity: min is String && Severity.all.contains(min) ? min : null,
      dropFingerprints: drop is List
          ? [
              for (final entry in drop)
                if (entry is String) entry,
            ]
          : const [],
      heartbeat: json['heartbeat'] != false,
      fetchedAt: now,
    );
  }

  static SenderConfig? fromStored(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['fetched_at']}');
    if (at == null) return null;
    return tryParse(json, at);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'enabled': enabled,
    'min_severity': minSeverity,
    'drop_fingerprints': dropFingerprints,
    'heartbeat': heartbeat,
    'fetched_at': fetchedAt.toUtc().toIso8601String(),
  };
}

class SenderState {
  SenderState({this.nextAttemptAt, this.failures = 0, this.config});

  DateTime? nextAttemptAt;
  int failures;
  SenderConfig? config;

  Map<String, Object?> toJson() => <String, Object?>{
    'next_attempt_at': nextAttemptAt?.toUtc().toIso8601String(),
    'failures': failures,
    'config': config?.toJson(),
  };

  static SenderState fromJson(Map<String, Object?>? json) {
    if (json == null) return SenderState();
    return SenderState(
      nextAttemptAt: DateTime.tryParse('${json['next_attempt_at']}'),
      failures: json['failures'] is int ? json['failures'] as int : 0,
      config: SenderConfig.fromStored(json['config']),
    );
  }
}

enum SendStatus {
  idle,

  complete,

  incomplete,

  backoff,

  disabled,

  leaseHeld,

  unsupported,
}

class SendReport {
  const SendReport(
    this.status, {
    this.requests = 0,
    this.accepted = const {},
    this.retryAt,
  });

  final SendStatus status;
  final int requests;
  final Set<String> accepted;
  final DateTime? retryAt;

  @override
  String toString() =>
      'SendReport($status, requests: $requests, accepted: ${accepted.length})';
}

class SenderTuning {
  const SenderTuning({
    this.maxEventsPerRequest = 10,
    this.maxExtrasPerRequest = 20,
    this.maxRequestBytes = 900 * 1024,
    this.singleEventRetruncateBytes = kRetruncateBytes,
    this.baseBackoff = const Duration(seconds: 30),
    this.transientBackoffCap = const Duration(minutes: 30),
    this.notFoundBackoffCap = const Duration(hours: 6),
    this.clientErrorBackoff = const Duration(hours: 24),
    this.connectionTimeout = const Duration(seconds: 8),
    this.requestTimeout = const Duration(seconds: 20),
    this.leaseStaleAfter = const Duration(seconds: 60),
  });

  final int maxEventsPerRequest;
  final int maxExtrasPerRequest;
  final int maxRequestBytes;
  final int singleEventRetruncateBytes;
  final Duration baseBackoff;
  final Duration transientBackoffCap;
  final Duration notFoundBackoffCap;
  final Duration clientErrorBackoff;
  final Duration connectionTimeout;
  final Duration requestTimeout;
  final Duration leaseStaleAfter;
}

class SendLease {
  SendLease(
    Directory root, {
    DateTime Function()? now,
    this.staleAfter = const Duration(seconds: 60),
    this.verifyDelay = const Duration(milliseconds: 50),
  }) : file = File(p.join(root.path, 'send.lock')),
       _now = now ?? DateTime.now;

  final File file;
  final Duration staleAfter;
  final Duration verifyDelay;
  final DateTime Function() _now;
  String? _token;

  static final Random _random = Random.secure();

  String _payload(String token) => jsonEncode(<String, Object?>{
    'pid': pid,
    'ts': _now().toUtc().millisecondsSinceEpoch,
    'token': token,
  });

  Future<bool> tryAcquire() async {
    final token =
        '$pid-${_random.nextInt(1 << 32)}-${_now().microsecondsSinceEpoch}';
    try {
      await file.parent.create(recursive: true);
      await file.create(exclusive: true);
      await file.writeAsString(_payload(token), flush: true);
      _token = token;
      return true;
    } on FileSystemException {
    }

    final existing = await readJsonObject(file);
    final ts = existing?['ts'];
    DateTime? heldSince;
    if (ts is int) {
      heldSince = DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true);
    }
    if (heldSince == null) {
      try {
        heldSince = (await file.stat()).modified;
      } catch (_) {
        heldSince = _now();
      }
    }
    if (_now().difference(heldSince) < staleAfter) return false;

    try {
      await writeStringAtomic(file, _payload(token));
      await Future<void>.delayed(verifyDelay);
      final after = await readJsonObject(file);
      if (after?['token'] == token) {
        _token = token;
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> renew() async {
    final token = _token;
    if (token == null) return;
    try {
      final current = await readJsonObject(file);
      if (current?['token'] == token) {
        await writeStringAtomic(file, _payload(token));
      }
    } catch (_) {}
  }

  Future<void> release() async {
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      final current = await readJsonObject(file);
      if (current?['token'] == token) await file.delete();
    } catch (_) {}
  }
}

class _Response {
  _Response(this.status, this.body, this.retryAfter);
  final int status;
  final String body;
  final Duration? retryAfter;
}

enum _Outcome { proceed, stop }

class DiagnosticsSender {
  DiagnosticsSender({
    required Directory root,
    required this.outbox,
    required this.endpoint,
    required this.apiKey,
    HttpClientFactory? clientFactory,
    DateTime Function()? now,
    this.stats,
    this.onDelivery,
    this.heartbeat,
    this._allowed,
    this.confirmAllowed,
    this.mutation,
    this.tuning = const SenderTuning(),
  }) : root = root,
       _clientFactory = clientFactory ?? HttpClient.new,
       _now = now ?? DateTime.now,
       _lease = SendLease(root, now: now, staleAfter: tuning.leaseStaleAfter);

  final Directory root;
  final Outbox outbox;
  final Uri endpoint;
  final String apiKey;
  final PipelineStats? stats;
  final DeliveryListener? onDelivery;
  final HeartbeatSource? heartbeat;
  final SenderTuning tuning;
  final HttpClientFactory _clientFactory;
  final DateTime Function() _now;
  final SendLease _lease;
  final bool Function()? _allowed;
  final Future<bool> Function()? confirmAllowed;
  final StorageMutation? mutation;
  final Set<HttpClient> _clients = {};
  bool _cancelled = false;

  bool get _canSend => !_cancelled && (_allowed?.call() ?? true);

  void cancel() {
    _cancelled = true;
    for (final client in _clients) {
      client.close(force: true);
    }
  }

  File get _stateFile => File(p.join(root.path, 'sender_state.json'));

  SendLease get lease => _lease;

  Future<SenderState> loadState() async =>
      SenderState.fromJson(await readJsonObject(_stateFile));

  Future<void> _saveState(SenderState state) async {
    if (!_canSend) return;
    try {
      await mutateStorage(
        mutation,
        () => writeJsonAtomic(_stateFile, state.toJson()),
      );
    } catch (_) {}
  }

  Future<SendReport> flush({bool force = false, Duration? budget}) async {
    if (kIsWeb) return const SendReport(SendStatus.unsupported);
    if (!_canSend) return const SendReport(SendStatus.idle);
    final clock = Stopwatch()..start();
    if (await mutateStorage(mutation, _lease.tryAcquire) != true) {
      return const SendReport(SendStatus.leaseHeld);
    }
    final accepted = <String>{};
    var requests = 0;
    try {
      if (!_canSend) return const SendReport(SendStatus.idle);
      await outbox.sweep();
      final state = await loadState();
      final now = _now();

      final config = state.config;
      if (config != null && config.isFresh(now) && !config.enabled) {
        return const SendReport(SendStatus.disabled);
      }
      final next = state.nextAttemptAt;
      if (!force && next != null && now.isBefore(next)) {
        return SendReport(SendStatus.backoff, retryAt: next);
      }

      final all = await outbox.pending();
      final items = _eligible(
        all,
        config != null && config.isFresh(now) ? config : null,
      );
      Heartbeat? due;
      final fresh = config != null && config.isFresh(now) ? config : null;
      if (fresh == null || fresh.heartbeat) {
        try {
          due = await heartbeat?.next();
        } catch (_) {
          due = null;
        }
      }
      if (items.isEmpty && due == null) {
        return const SendReport(SendStatus.idle);
      }

      final batches = planBatches(items, tuning);
      if (batches.isEmpty) batches.add(<OutboxItem>[]);
      var complete = true;
      for (final batch in batches) {
        if (!_canSend || (budget != null && clock.elapsed >= budget)) {
          complete = false;
          break;
        }
        await mutateStorage(mutation, _lease.renew);
        final context = _FlushContext(
          state: state,
          clock: clock,
          budget: budget,
          accepted: accepted,
          heartbeat: due,
        );
        final outcome = await _sendBatch(batch, context);
        requests += context.requests;
        due = null;
        if (outcome == _Outcome.stop) {
          complete = false;
          break;
        }
      }
      if (complete) {
        state
          ..failures = 0
          ..nextAttemptAt = null;
        await _saveState(state);
        return SendReport(
          SendStatus.complete,
          requests: requests,
          accepted: accepted,
        );
      }
      await _saveState(state);
      return SendReport(
        SendStatus.incomplete,
        requests: requests,
        accepted: accepted,
        retryAt: state.nextAttemptAt,
      );
    } catch (_) {
      if (_canSend) await stats?.increment(PipelineStats.sendFailures);
      return SendReport(
        SendStatus.incomplete,
        requests: requests,
        accepted: accepted,
      );
    } finally {
      await mutateStorage(mutation, _lease.release);
    }
  }

  List<OutboxItem> _eligible(List<OutboxItem> all, SenderConfig? config) {
    final minRank = config?.minSeverity == null
        ? -1
        : Severity.rank(config!.minSeverity!);
    final dropped = (config?.dropFingerprints ?? const <String>[]).toSet();
    final extras = <OutboxItem>[];
    final events = <OutboxItem>[];
    for (final item in all) {
      switch (item.type) {
        case OutboxItemType.event:
          if (Severity.rank(item.severity) < minRank) continue;
          if (item.fingerprint != null && dropped.contains(item.fingerprint)) {
            continue;
          }
          events.add(item);
        case OutboxItemType.counts || OutboxItemType.feedback:
          extras.add(item);
      }
    }
    events.sort((a, b) {
      final bySeverity = Severity.rank(
        b.severity,
      ).compareTo(Severity.rank(a.severity));
      return bySeverity != 0 ? bySeverity : a.modified.compareTo(b.modified);
    });
    return [...extras, ...events];
  }

  static List<List<OutboxItem>> planBatches(
    List<OutboxItem> items,
    SenderTuning tuning,
  ) {
    final batches = <List<OutboxItem>>[];
    var current = <OutboxItem>[];
    var events = 0;
    var extras = 0;
    var bytes = 0;
    for (final item in items) {
      final size = item.bytes + 64;
      final isEvent = item.type == OutboxItemType.event;
      final wouldOverflow =
          current.isNotEmpty &&
          (bytes + size > tuning.maxRequestBytes ||
              (isEvent && events + 1 > tuning.maxEventsPerRequest) ||
              (!isEvent && extras + 1 > tuning.maxExtrasPerRequest));
      if (wouldOverflow) {
        batches.add(current);
        current = <OutboxItem>[];
        events = 0;
        extras = 0;
        bytes = 0;
      }
      current.add(item);
      bytes += size;
      if (isEvent) {
        events += 1;
      } else {
        extras += 1;
      }
    }
    if (current.isNotEmpty) batches.add(current);
    return batches;
  }

  Iterable<String> _eventIds(List<OutboxItem> batch) => [
    for (final item in batch)
      if (item.type == OutboxItemType.event) item.ackId,
  ];

  Future<_Outcome> _sendBatch(
    List<OutboxItem> batch,
    _FlushContext context, {
    bool retruncated = false,
  }) async {
    if (!_canSend) return _Outcome.stop;
    onDelivery?.call(_eventIds(batch), DeliveryState.sending);

    await mutateStorage(mutation, _lease.renew);
    if (!_canSend) return _Outcome.stop;
    _Response response;
    try {
      context.requests += 1;
      response = await _post(batch, context);
    } catch (_) {
      if (!await _confirmSending()) return _Outcome.stop;
      context.returnHeartbeat();
      final budget = context.budget;
      if (budget != null && context.clock.elapsed >= budget) {
        onDelivery?.call(_eventIds(batch), DeliveryState.retryLater);
        return _Outcome.stop;
      }
      await _failed(context, _FailureClass.transient, batch);
      return _Outcome.stop;
    }

    if (!await _confirmSending()) return _Outcome.stop;
    final status = response.status;
    if (status >= 200 && status < 300) {
      return _handleSuccess(batch, response, context);
    }
    context.returnHeartbeat();
    if (status == 413) return _handle413(batch, context, retruncated);
    if (status == 429 || status >= 500) {
      await _failed(
        context,
        _FailureClass.transient,
        batch,
        retryAfter: response.retryAfter,
      );
      return _Outcome.stop;
    }
    if (status == 404) {
      await _failed(context, _FailureClass.notFound, batch);
      return _Outcome.stop;
    }
    if (status >= 400) {
      await _failed(context, _FailureClass.clientError, batch);
      return _Outcome.stop;
    }
    await _failed(context, _FailureClass.transient, batch);
    return _Outcome.stop;
  }

  Future<_Outcome> _handleSuccess(
    List<OutboxItem> batch,
    _Response response,
    _FlushContext context,
  ) async {
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {}
    final carried = context.inFlightHeartbeat;
    context.inFlightHeartbeat = null;
    if (carried != null) {
      await _settleHeartbeat(
        carried,
        decoded is Map
            ? HealthAnswer.parse(decoded['health'])
            : const HealthAnswer(HealthOutcome.unknown),
      );
    }
    if (decoded is! Map) {
      await _failed(context, _FailureClass.transient, batch);
      return _Outcome.stop;
    }

    final accepted = <String>{};
    final acceptedRaw = decoded['accepted'];
    if (acceptedRaw is List) {
      for (final entry in acceptedRaw) {
        if (entry is String) accepted.add(entry);
        if (entry is Map && entry['id'] is String) {
          accepted.add(entry['id'] as String);
        }
      }
    }
    final permanent = <String>{};
    final retryable = <String>{};
    final rejectedRaw = decoded['rejected'];
    if (rejectedRaw is List) {
      for (final entry in rejectedRaw) {
        if (entry is! Map) continue;
        final id = entry['id'];
        if (id is! String) continue;
        if (entry['permanent'] == true) {
          permanent.add(id);
        } else {
          retryable.add(id);
        }
      }
    }

    final config = SenderConfig.tryParse(decoded['config'], _now());
    if (config != null) context.state.config = config;

    final delivered = <String>[];
    final refused = <String>[];
    var unresolved = 0;
    for (final item in batch) {
      final id = item.ackId;
      final isEvent = item.type == OutboxItemType.event;
      if (accepted.contains(id)) {
        await outbox.delete(item);
        context.accepted.add(id);
        if (isEvent) delivered.add(id);
        if (isEvent) await stats?.increment(PipelineStats.sent);
      } else if (permanent.contains(id)) {
        await outbox.delete(item);
        if (isEvent) refused.add(id);
        await stats?.increment(PipelineStats.droppedPermanent);
      } else {
        unresolved += 1;
        if (retryable.contains(id)) {
          await stats?.increment(PipelineStats.rejectedRetryable);
        }
      }
    }
    if (delivered.isNotEmpty) onDelivery?.call(delivered, DeliveryState.sent);
    if (refused.isNotEmpty) onDelivery?.call(refused, DeliveryState.rejected);

    if (unresolved == 0) {
      await stats?.markSuccess();
      return _Outcome.proceed;
    }
    final pendingEvents = [
      for (final item in batch)
        if (item.type == OutboxItemType.event &&
            !accepted.contains(item.ackId) &&
            !permanent.contains(item.ackId))
          item.ackId,
    ];
    onDelivery?.call(pendingEvents, DeliveryState.retryLater);
    context.state.failures += 1;
    context.state.nextAttemptAt = _now().add(
      _backoffFor(_FailureClass.transient, context.state.failures, null),
    );
    await stats?.increment(PipelineStats.sendFailures);
    if (delivered.isNotEmpty || refused.isNotEmpty) await stats?.markSuccess();
    return _Outcome.stop;
  }

  Future<void> _settleHeartbeat(Heartbeat carried, HealthAnswer answer) async {
    try {
      await heartbeat?.resolve(carried, answer);
    } catch (_) {}
    if (answer.outcome == HealthOutcome.permanent) {
      await stats?.increment(PipelineStats.healthDropped);
    }
  }

  Future<_Outcome> _handle413(
    List<OutboxItem> batch,
    _FlushContext context,
    bool retruncated,
  ) async {
    if (batch.length > 1) {
      final half = batch.length ~/ 2;
      final first = await _sendBatch(batch.sublist(0, half), context);
      if (first == _Outcome.stop) return _Outcome.stop;
      return _sendBatch(batch.sublist(half), context);
    }

    final item = batch.single;
    final limit = tuning.singleEventRetruncateBytes;
    if (retruncated) {
      await outbox.delete(item);
      await stats?.increment(PipelineStats.droppedOversize);
      onDelivery?.call([item.ackId], DeliveryState.rejected);
      return _Outcome.proceed;
    }
    if (item.type != OutboxItemType.event || item.bytes <= limit) {
      await _failed(context, _FailureClass.clientError, batch);
      return _Outcome.stop;
    }
    final json = Map<String, Object?>.from(item.json);
    shrinkEnvelope(json, limit: limit);
    json['truncated'] = true;
    await outbox.rewrite(item, json);
    final smaller = OutboxItem(
      type: item.type,
      file: item.file,
      json: json,
      bytes: jsonBytes(json),
      modified: item.modified,
    );
    return _sendBatch([smaller], context, retruncated: true);
  }

  Future<void> _failed(
    _FlushContext context,
    _FailureClass failure,
    List<OutboxItem> batch, {
    Duration? retryAfter,
  }) async {
    final state = context.state;
    state.failures += 1;
    state.nextAttemptAt = _now().add(
      _backoffFor(failure, state.failures, retryAfter),
    );
    await stats?.increment(PipelineStats.sendFailures);
    onDelivery?.call(_eventIds(batch), DeliveryState.retryLater);
  }

  Duration _backoffFor(
    _FailureClass failure,
    int failures,
    Duration? retryAfter,
  ) {
    if (failure == _FailureClass.clientError) return tuning.clientErrorBackoff;
    final cap = failure == _FailureClass.notFound
        ? tuning.notFoundBackoffCap
        : tuning.transientBackoffCap;
    final exponent = min(max(failures - 1, 0), 20);
    var delay = tuning.baseBackoff * pow(2, exponent).toInt();
    if (retryAfter != null && retryAfter > delay) delay = retryAfter;
    return delay > cap ? cap : delay;
  }

  Future<bool> _confirmSending() async {
    final confirm = confirmAllowed;
    return _canSend && (confirm == null || await confirm()) && _canSend;
  }

  Future<_Response> _post(List<OutboxItem> batch, _FlushContext context) async {
    final events = <Object?>[];
    final counts = <Object?>[];
    final feedback = <Object?>[];
    for (final item in batch) {
      switch (item.type) {
        case OutboxItemType.event:
          events.add(item.json);
        case OutboxItemType.counts:
          counts.add(item.json);
        case OutboxItemType.feedback:
          feedback.add(item.json);
      }
    }
    final carried = context.takeHeartbeat();
    final body = <String, Object?>{
      'schema': kEnvelopeSchema,
      'events': events,
      if (counts.isNotEmpty) 'counts': counts,
      if (feedback.isNotEmpty) 'feedback': feedback,
      if (carried != null) 'health': carried.payload,
    };
    return _postBytes(
      endpoint,
      gzip.encode(utf8.encode(jsonEncode(body))),
      headers: {
        HttpHeaders.contentEncodingHeader: 'gzip',
        'apikey': apiKey,
        HttpHeaders.authorizationHeader: 'Bearer $apiKey',
      },
      requestTimeout: () => context.remaining(tuning.requestTimeout),
    );
  }

  Future<void> postLegacy(
    Uri uri,
    Map<String, Object?> row, {
    required Map<String, String> headers,
  }) async {
    final response = await _postBytes(
      uri,
      utf8.encode(jsonEncode(row)),
      headers: headers,
      requestTimeout: () => tuning.requestTimeout,
    );
    if (response.status < 200 || response.status >= 300) {
      throw HttpException('Legacy diagnostics insert failed', uri: uri);
    }
  }

  Future<_Response> _postBytes(
    Uri uri,
    List<int> bytes, {
    required Map<String, String> headers,
    required Duration Function() requestTimeout,
  }) async {
    if (!await _confirmSending()) {
      throw const HttpException('Diagnostics sending disabled');
    }
    final client = _clientFactory()
      ..connectionTimeout = tuning.connectionTimeout;
    _clients.add(client);
    var checking = false;
    final consentWatch = confirmAllowed == null
        ? null
        : Timer.periodic(const Duration(milliseconds: 100), (_) async {
            if (checking) return;
            checking = true;
            try {
              if (!await _confirmSending()) client.close(force: true);
            } catch (_) {
              client.close(force: true);
            } finally {
              checking = false;
            }
          });
    try {
      final timeout = requestTimeout();
      final request = await client.postUrl(uri).timeout(timeout);
      final started = await mutateStorage(mutation, () {
        if (!_canSend) return null;
        request.headers.contentType = ContentType.json;
        headers.forEach(request.headers.set);
        request.contentLength = bytes.length;
        request.add(bytes);
        final response = request.close().timeout(timeout);
        unawaited(response.then<void>((_) {}, onError: (Object _) {}));
        return (response: response);
      });
      if (started == null) {
        throw const HttpException('Diagnostics sending disabled');
      }
      final response = await started.response;
      final text = await utf8.decoder.bind(response).join().timeout(timeout);
      Duration? retryAfter;
      final header = response.headers.value(HttpHeaders.retryAfterHeader);
      final seconds = header == null ? null : int.tryParse(header.trim());
      if (seconds != null && seconds >= 0) {
        retryAfter = Duration(seconds: seconds);
      }
      return _Response(response.statusCode, text, retryAfter);
    } finally {
      consentWatch?.cancel();
      _clients.remove(client);
      client.close(force: true);
    }
  }
}

enum _FailureClass { transient, notFound, clientError }

class _FlushContext {
  _FlushContext({
    required this.state,
    required this.clock,
    required this.budget,
    required this.accepted,
    this.heartbeat,
  });

  final SenderState state;
  final Stopwatch clock;
  final Duration? budget;
  final Set<String> accepted;
  int requests = 0;

  Heartbeat? heartbeat;

  Heartbeat? inFlightHeartbeat;

  Heartbeat? takeHeartbeat() {
    final taken = heartbeat;
    heartbeat = null;
    inFlightHeartbeat = taken;
    return taken;
  }

  void returnHeartbeat() {
    final back = inFlightHeartbeat;
    inFlightHeartbeat = null;
    if (back != null) heartbeat = back;
  }

  Duration remaining(Duration normal) {
    final limit = budget;
    if (limit == null) return normal;
    final left = limit - clock.elapsed;
    if (left <= Duration.zero) return const Duration(milliseconds: 1);
    return left < normal ? left : normal;
  }
}
