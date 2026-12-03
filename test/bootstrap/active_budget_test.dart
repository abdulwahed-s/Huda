import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/bootstrap/bootstrap.dart';

const _budget = Duration(seconds: 8);

void main() {
  test('a frozen interval costs at most one second of the budget', () {
    fakeAsync((async) {
      final work = Completer<void>();
      var paused = Duration.zero;
      Object? failure;
      withinActiveBudget(
        work.future,
        _budget,
        elapsed: () => async.elapsed + paused,
      ).then<void>((_) {}, onError: (Object error) => failure = error);

      async.elapse(const Duration(seconds: 2));
      // The process cannot run a timer while frozen. The next timer callback
      // sees the entire jump on the monotonic clock.
      paused = const Duration(minutes: 4);
      async.elapse(const Duration(milliseconds: 250));
      expect(failure, isNull);

      async.elapse(const Duration(milliseconds: 4750));
      expect(failure, isNull);
      async.elapse(const Duration(milliseconds: 250));
      expect(failure, isA<TimeoutException>());
      expect(async.periodicTimerCount, 0);
      work.complete();
      async.flushMicrotasks();
    });
  });

  test('uninterrupted work times out at eight seconds', () {
    fakeAsync((async) {
      final work = Completer<void>();
      TimeoutException? failure;
      withinActiveBudget(
        work.future,
        _budget,
        elapsed: () => async.elapsed,
      ).then<void>(
        (_) {},
        onError: (Object error) => failure = error as TimeoutException,
      );

      async.elapse(const Duration(milliseconds: 7999));
      expect(failure, isNull);
      async.elapse(const Duration(milliseconds: 1));
      expect(failure?.duration, _budget);
      expect(failure?.message, 'Critical bootstrap step timed out');
      expect(async.periodicTimerCount, 0);
      work.completeError(StateError('late failure'));
      async.flushMicrotasks();
    });
  });

  test('success passes through and cancels ticking', () {
    fakeAsync((async) {
      final work = Completer<int>();
      int? result;
      withinActiveBudget(
        work.future,
        _budget,
        elapsed: () => async.elapsed,
      ).then((value) => result = value);
      work.complete(42);
      async.flushMicrotasks();

      expect(result, 42);
      expect(async.periodicTimerCount, 0);
    });
  });

  test(
    'failure passes through with its original stack and cancels ticking',
    () {
      fakeAsync((async) {
        final work = Completer<void>();
        final originalError = StateError('critical service failed');
        final originalStack = StackTrace.fromString('critical service stack');
        (Object, StackTrace)? failure;
        withinActiveBudget(
          work.future,
          _budget,
          elapsed: () => async.elapsed,
        ).then<void>(
          (_) => fail('The failed work completed successfully'),
          onError: (Object error, StackTrace stack) {
            failure = (error, stack);
          },
        );
        work.completeError(originalError, originalStack);
        async.flushMicrotasks();

        expect(failure?.$1, same(originalError));
        expect(failure?.$2, same(originalStack));
        expect(async.periodicTimerCount, 0);
      });
    },
  );

  test('a timed-out waiter and retry share one critical run', () {
    fakeAsync((async) {
      final work = Completer<void>();
      var calls = 0;
      final services = CriticalServices(() {
        calls++;
        return work.future;
      });
      final firstRun = services.run();
      Object? failure;
      withinActiveBudget(
        firstRun,
        _budget,
        elapsed: () => async.elapsed,
      ).then<void>((_) {}, onError: (Object error) => failure = error);
      async.elapse(_budget);
      expect(failure, isA<TimeoutException>());

      final retry = services.run();
      expect(retry, same(firstRun));
      var recovered = false;
      retry.then((_) => recovered = true);
      work.complete();
      async.flushMicrotasks();

      expect(recovered, isTrue);
      expect(services.run(), same(firstRun));
      expect(calls, 1);
    });
  });

  test('a real critical failure clears the run and permits a retry', () async {
    final work = Completer<void>();
    final error = StateError('critical initialization failed');
    final stack = StackTrace.fromString('critical initialization stack');
    var calls = 0;
    final services = CriticalServices(() async {
      if (++calls == 1) await work.future;
    });

    final firstRun = services.run();
    expect(services.run(), same(firstRun));
    final checked = firstRun.then<void>(
      (_) => fail('Expected the first critical run to fail'),
      onError: (Object received, StackTrace receivedStack) {
        expect(received, same(error));
        expect(receivedStack.toString(), stack.toString());
      },
    );
    work.completeError(error, stack);
    await checked;

    final retry = services.run();
    expect(retry, isNot(same(firstRun)));
    await retry;
    expect(services.run(), same(retry));
    expect(calls, 2);
  });
}
