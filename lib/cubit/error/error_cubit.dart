import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/mixins/safe_emit.dart';

part 'error_state.dart';

enum _FeedbackPhase { none, submitting, submitted, failed }

class ErrorCubit extends Cubit<ErrorState> with SafeEmit<ErrorState> {
  ErrorCubit({@visibleForTesting bool? debugMode})
    : _debugMode = debugMode ?? kDebugMode,
      super(ErrorInitial());

  final bool _debugMode;
  StreamSubscription<DeliveryUpdate>? _updates;
  FlutterErrorDetails? _details;
  String? _eventId;
  DeliveryState _delivery = DeliveryState.saved;
  _FeedbackPhase _phase = _FeedbackPhase.none;

  Future<void> sendFlutterError(FlutterErrorDetails details) async {
    if (details.silent) return;
    _details = details;
    if (_debugMode) return;
    if (!await CrashReporter.canReport()) {
      emit(ErrorReportingDisabled());
      return;
    }
    _follow(CrashReporter.eventIdFor(details.exception));
  }

  Future<void> retry() async {
    if (_debugMode) return;
    emit(ErrorLoading());
    try {
      if (_eventId == null) {
        final details = _details;
        if (details != null) {
          _follow(
            CrashReporter.report(
              details.exception,
              details.stack,
              source: 'flutter',
              flutterLibrary: details.library,
            ),
            announce: false,
          );
        }
      }
      await CrashReporter.awaitPendingWrites();
      await CrashReporter.flushNow(force: true);
    } catch (_) {}
    _publish();
  }

  Future<void> submitFeedback(String message, {String? contactEmail}) async {
    final id = _eventId;
    if (id == null) return;
    _phase = _FeedbackPhase.submitting;
    _publish();
    final saved = await CrashReporter.submitFeedback(
      id,
      message,
      contactEmail: contactEmail,
    );
    _phase = saved ? _FeedbackPhase.submitted : _FeedbackPhase.failed;
    _publish();
  }

  void _follow(String? eventId, {bool announce = true}) {
    if (eventId == null) {
      emit(ErrorFailure(message: 'No report was created for this error'));
      return;
    }
    _eventId = eventId;
    _delivery = CrashReporter.deliveryOf(eventId) ?? DeliveryState.saved;
    _updates?.cancel();
    _updates = CrashReporter.deliveryUpdates
        .where((update) => update.eventId == eventId)
        .listen((update) {
          _delivery = update.state;
          _publish();
        });
    if (announce) _publish();
  }

  void _publish() {
    final id = _eventId;
    if (id == null) return;
    emit(switch (_phase) {
      _FeedbackPhase.none => ErrorLoaded(docId: id, delivery: _delivery),
      _FeedbackPhase.submitting => ErrorSubmitting(
        docId: id,
        delivery: _delivery,
      ),
      _FeedbackPhase.submitted => ErrorSubmitted(
        docId: id,
        delivery: _delivery,
      ),
      _FeedbackPhase.failed => ErrorFeedbackFailure(
        docId: id,
        delivery: _delivery,
      ),
    });
  }

  @override
  Future<void> close() async {
    await _updates?.cancel();
    return super.close();
  }
}
