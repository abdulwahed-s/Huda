import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/diagnostics/diagnostics_lab.dart';
import 'package:huda/core/diagnostics/diagnostics_reporter.dart'
    show TestQueueSnapshot;
import 'package:huda/presentation/widgets/design/huda_dialog.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:workmanager/workmanager.dart';

class DiagnosticsLabSection extends StatelessWidget {
  const DiagnosticsLabSection({super.key});

  static const title = 'Huda Diagnostics Lab';

  @override
  Widget build(BuildContext context) => HudaSection(
    title: title,
    children: [
      HudaSettingsRow(
        icon: Icons.science_outlined,
        title: 'Open diagnostics lab',
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push<void>(MaterialPageRoute(builder: (_) => const _LabPage())),
      ),
    ],
  );
}

class _LabPage extends StatefulWidget {
  const _LabPage();

  @override
  State<_LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<_LabPage> {
  late var _snapshot = _inspect();
  String? _status;
  bool _sending = false;
  final _allocation = DiagnosticsLabAllocation();
  bool _iPhoneAllocating = false;
  final _items = const JsonEncoder.withIndent('  ');

  bool get _apple => Platform.isIOS || Platform.isMacOS;

  Future<void> _run(FutureOr<String> Function() action) async {
    try {
      final status = await action();
      if (mounted) setState(() => _status = status);
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    }
  }

  Future<TestQueueSnapshot?> _inspect() async {
    final reporter = CrashReporter.instance;
    await reporter.awaitPendingWrites();
    await reporter.collectNative();
    return reporter.inspectTestQueue();
  }

  Future<void> _send() async {
    final target = DiagnosticsLabConfig.stubEndpoint;
    final approved = await showHudaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send queued lab data?'),
        content: Text(
          target == null
              ? 'This sends lab events, feedback and heartbeat data to production. Use the approved device group only.'
              : 'This sends lab data to the local stub at $target.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send now'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true || _sending) return;
    setState(() => _sending = true);
    try {
      final result = await CrashReporter.instance.sendTestQueue();
      if (mounted) {
        setState(() {
          _status = result == null
              ? 'Send unavailable. Check consent and connectivity.'
              : '${result.status.name} · ${result.requests} requests · ${result.accepted.length} accepted';
          _snapshot = _inspect();
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _throwAsync() {
    unawaited(
      Future<void>.delayed(Duration.zero, () {
        throw StateError('Lab unawaited asynchronous throw');
      }),
    );
  }

  void _buildFailure({required bool string}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(body: _LabBuildFailure(string: string)),
      ),
    );
  }

  Future<void> _emitAfterClose() async {
    final cubit = _LabCubit();
    await cubit.close();
    cubit.emitAfterClose();
  }

  void _task(String name) => _run(() async {
    await Workmanager().registerOneOffTask(name, name);
    return 'Job queued. Wait for it to run, then refresh.';
  });

  void _native(String mode) => _run(() async {
    final accepted = await DiagnosticsLabConfig.nativeTrigger(mode);
    return accepted
        ? 'Native trigger dispatched'
        : 'Native trigger unavailable';
  });

  Future<void> _allocate() async {
    final confirmed = await showHudaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Allocate until killed by the OS?'),
        content: const Text(
          'Use a disposable physical test device. Keep the app in the foreground to observe the exit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start allocation'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _allocation.isRunning || _iPhoneAllocating) return;
    setState(() {
      if (Platform.isIOS) {
        _iPhoneAllocating = true;
      } else {
        _allocation.start();
      }
      _status = 'Allocating ${DiagnosticsLabAllocation.blockSizeMiB} MiB every '
          '${DiagnosticsLabAllocation.interval.inMilliseconds} ms';
    });
    if (Platform.isIOS) {
      final status = await DiagnosticsLabConfig.runIPhoneJetsam(fromLaunch: false);
      if (mounted) {
        setState(() {
          _iPhoneAllocating = false;
          _status = status;
        });
      }
    }
  }

  void _stopAllocation() {
    if (_iPhoneAllocating) {
      unawaited(DiagnosticsLabConfig.stopIPhoneJetsam(fromLaunch: false));
    }
    _allocation.stop();
  }

  void _instructions(String title, String content) {
    showHudaDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SelectableText(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void _script(String id) => _instructions(
    'Device test $id',
    'Follow $id in DEVICE_TEST_SCRIPT.md for the device commands and expected evidence.',
  );

  @override
  void dispose() {
    _stopAllocation();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget trigger(String title, VoidCallback action) =>
        OutlinedButton(onPressed: action, child: Text(title));
    return Scaffold(
      appBar: AppBar(title: const Text(DiagnosticsLabSection.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Install ${DiagnosticsLabConfig.scope.installId}\n'
            'Channel ${DiagnosticsLabConfig.scope.channel}',
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _sending ? null : _send,
                child: const Text('Send now'),
              ),
              OutlinedButton(
                onPressed: () => setState(() => _snapshot = _inspect()),
                child: const Text('Refresh'),
              ),
            ],
          ),
          if (_status case final status?) Text(status),
          const SizedBox(height: 16),
          Text('Triggers', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              trigger(
                'Throw in button',
                () => throw StateError('Lab button throw'),
              ),
              trigger('Unawaited async throw', _throwAsync),
              trigger('Throw in build', () => _buildFailure(string: false)),
              trigger(
                'Throw a string in build',
                () => _buildFailure(string: true),
              ),
              trigger('Emit after close', _emitAfterClose),
              if (Platform.isAndroid) ...[
                trigger(
                  'WorkManager throw',
                  () => _task(DiagnosticsLabConfig.task),
                ),
                trigger(
                  'WorkManager async throw',
                  () => _task(DiagnosticsLabConfig.asyncTask),
                ),
                trigger('JVM main thread', () => _native('jvm_main')),
                trigger('JVM background thread', () => _native('jvm_bg')),
                trigger('Android native signal', () => _native('native')),
                trigger('Android ANR · tap again', () => _native('anr')),
                trigger(
                  'Prayer plugin handled failure',
                  () => _native('handled'),
                ),
                trigger('Direct boot service', () => _script('M15')),
                trigger(
                  'Crash on next two launches',
                  () => _run(() async {
                    await DiagnosticsLabConfig.armStartupTrigger();
                    return 'Armed. Close and relaunch the app three times.';
                  }),
                ),
                trigger('Backup and restore', () => _script('M24')),
              ],
              if (_apple) ...[
                trigger('Apple fatalError', () => _native('fatal')),
                trigger('Apple bad pointer', () => _native('badptr')),
                trigger('Raise NSException', () => _native('nsexception')),
                trigger('Block Apple main thread', () => _native('hang')),
                trigger('Apple handled failure', () => _native('handled')),
              ],
              if (Platform.isIOS || Platform.isAndroid) ...[
                trigger(
                  Platform.isIOS ? 'Foreground jetsam' : 'Foreground LMK',
                  _allocate,
                ),
                if (_allocation.isRunning || _iPhoneAllocating)
                  trigger('Stop allocation', () => setState(_stopAllocation)),
                trigger('Crash then update', () => _script('M16')),
              ],
              if (Platform.isWindows) ...[
                trigger('Windows null write', () => _native('null_write')),
                trigger('Windows fast-fail', () => _native('fastfail')),
                trigger(
                  'Windows stack overflow',
                  () => _native('stack_overflow'),
                ),
                trigger('Windows hang · click app', () => _native('hang')),
              ],
              if (Platform.isLinux) ...[
                trigger('Linux null write', () => _native('linuxNullWrite')),
                trigger('Linux abort', () => _native('linuxAbort')),
                trigger('Linux GTK hang', () => _native('linuxBlockGtk')),
                trigger(
                  'SIGKILL app child',
                  () => _instructions(
                    'SIGKILL app child',
                    'Run this from the disposable test desktop: kill -KILL $pid',
                  ),
                ),
                trigger('SIGKILL tray daemon', () => _script('W08')),
              ],
              if (Platform.isWindows || Platform.isLinux)
                trigger('Throw in companion', () => _script('W05')),
              trigger('Stub returns 400', () => _script('M20')),
              trigger(
                'Queue 12 near-limit events',
                () => _run(() async {
                  final count = await CrashReporter.instance.queueTestBatch();
                  if (mounted) setState(() => _snapshot = _inspect());
                  return '$count synthetic events queued';
                }),
              ),
              trigger('Offline crash and reconnect', () => _script('M22')),
            ],
          ),
          const SizedBox(height: 16),
          FutureBuilder<TestQueueSnapshot?>(
            future: _snapshot,
            builder: (context, state) {
              if (state.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final data = state.data;
              if (data == null) {
                return const Text(
                  'Queue unavailable. Check diagnostics consent.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExpansionTile(
                    title: Text('Outbox (${data.outbox.length})'),
                    children: [
                      for (final item in data.outbox)
                        ExpansionTile(
                          title: Text(
                            '${item.json['kind'] ?? item.type.name} · ${item.bytes} B',
                          ),
                          subtitle: Text(item.ackId),
                          children: [SelectableText(_items.convert(item.json))],
                        ),
                    ],
                  ),
                  ExpansionTile(
                    title: Text('Sessions (${data.sessions.length})'),
                    children: [
                      for (final session in data.sessions)
                        ExpansionTile(
                          title: Text(session.sessionId),
                          children: [
                            SelectableText(_items.convert(session.toJson())),
                          ],
                        ),
                    ],
                  ),
                  ExpansionTile(
                    title: const Text('Pipeline stats'),
                    children: [SelectableText(_items.convert(data.stats))],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LabCubit extends Cubit<int> {
  _LabCubit() : super(0);

  void emitAfterClose() => emit(1);
}

class _LabBuildFailure extends StatelessWidget {
  const _LabBuildFailure({required this.string});

  final bool string;

  @override
  Widget build(BuildContext context) {
    if (string) throw 'Lab string thrown in build';
    throw StateError('Lab exception thrown in build');
  }
}
