import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/l10n/app_localizations.dart';

/// Only the sender is persistent. Serialize edits so a slow write cannot
/// overwrite a later correction or clear.
abstract final class ShareSender {
  static const key = 'share_local_sender';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(storageNamespace: 'huda_share_sender'),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
    mOptions: MacOsOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );
  static Future<void>? _pending;
  static String? _session;
  static const _flag = 'share_sender_clear_pending';
  static bool clearPending = false;
  @visibleForTesting
  static Future<void> Function()? debugDelete;
  @visibleForTesting
  static bool? debugSessionOnly;
  static bool get _sessionOnly => debugSessionOnly ?? PlatformUtils.isWindows;

  // Only a deletion flag goes into ordinary preferences, never the name.
  static Future<void> _mark(bool value) async {
    clearPending = value;
    try {
      final prefs = CacheHelper.sharedPreferences;
      if (value) {
        await prefs.setBool(_flag, true);
      } else {
        await prefs.remove(_flag);
      }
    } catch (_) {
      // Still suppress the previous value for the lifetime of this process.
    }
  }

  static Future<String?> read() async {
    await _pending;
    if (_sessionOnly) return _session;
    try {
      clearPending |= CacheHelper.sharedPreferences.getBool(_flag) == true;
    } catch (_) {
      // Preferences may not be initialized in a standalone sheet.
    }
    if (clearPending) return null;
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String name) {
    final next = (_pending ?? Future<void>.value()).then((_) async {
      if (_sessionOnly) {
        _session = name.isEmpty ? null : name;
        return;
      }
      try {
        if (name.isEmpty) {
          await _mark(true);
          await (debugDelete?.call() ?? _storage.delete(key: key));
        } else {
          await _storage.write(key: key, value: name);
        }
        if (clearPending) await _mark(false);
      } catch (_) {
        /* Storage unavailable: keep the name in this sheet only. */
      }
    });
    _pending = next;
    return next.whenComplete(() {
      if (_pending == next) _pending = null;
    });
  }
}

class ShareNames extends StatefulWidget {
  const ShareNames({
    super.key,
    required this.allowRecipient,
    required this.enabled,
    required this.onChanged,
    this.studio = false,
    this.initial,
  });
  final bool allowRecipient, enabled;

  /// The names already on the card (sender, recipient), for a fresh field
  /// set over a card that kept them, such as a names sheet opened again.
  /// When set, the stored name is not read again.
  final (String, String)? initial;

  /// The card maker: no switches; a name is on the card when it's filled
  /// in, recipient first, with a note on where the names stay.
  final bool studio;
  final void Function(String?, String?) onChanged;
  @override
  State<ShareNames> createState() => _ShareNamesState();
}

class _ShareNamesState extends State<ShareNames> {
  final _from = TextEditingController(), _to = TextEditingController();
  bool _showFrom = false, _showTo = false, _edited = false;
  bool _failed = false;
  int _revision = 0;

  Future<void> _save(String value) async {
    final revision = ++_revision;
    await ShareSender.write(value);
    if (!mounted || revision != _revision) return;
    setState(() => _failed = value.isEmpty && ShareSender.clearPending);
  }

  @override
  void initState() {
    super.initState();
    if (widget.studio) _showFrom = _showTo = true;
    if (widget.initial case (final from, final to)) {
      _from.text = from;
      _to.text = to;
      return;
    }
    ShareSender.read().then((name) {
      if (!mounted || _edited) return;
      if (ShareSender.clearPending) setState(() => _failed = true);
      if (name == null) return;
      _from.text = name;
      if (_showFrom) _notify();
    });
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _notify() {
    final from = _from.text.trim(), to = _to.text.trim();
    widget.onChanged(
      _showFrom && from.isNotEmpty ? from : null,
      _showTo && to.isNotEmpty ? to : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    if (widget.studio) return _studio(context, l);
    Widget field(bool sender) {
      final hint = sender ? l.cardsSender : l.cardsRecipient;
      final label = sender ? l.cardsFrom('…') : l.cardsTo('…');
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: ValueKey(sender ? 'shareSender' : 'shareRecipient'),
                controller: sender ? _from : _to,
                enabled: widget.enabled,
                enableSuggestions: false,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(
                    RegExp(r"[^\p{L}\p{M} ’'.\-‌‍]", unicode: true),
                  ),
                  LengthLimitingTextInputFormatter(32),
                ],
                decoration: InputDecoration(
                  labelText: hint,
                  hintText: label,
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.edit_outlined, size: 17),
                ),
                onChanged: (value) {
                  if (sender) {
                    _edited = true;
                    if (_failed) setState(() => _failed = false);
                    unawaited(_save(value.trim()));
                  }
                  _notify();
                },
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              label: label,
              child: Switch(
                key: ValueKey(sender ? 'showSender' : 'showRecipient'),
                value: sender ? _showFrom : _showTo,
                onChanged: !widget.enabled
                    ? null
                    : (value) {
                        setState(() {
                          if (sender) {
                            _showFrom = value;
                          } else {
                            _showTo = value;
                          }
                        });
                        _notify();
                      },
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        field(true),
        if (_failed)
          Row(
            children: [
              Expanded(child: Semantics(liveRegion: true, child: Text(l.cardsClearFailed))),
              TextButton(
                onPressed: widget.enabled ? () => _save('') : null,
                child: Text(l.retry),
              ),
            ],
          ),
        if (widget.allowRecipient) field(false),
      ],
    );
  }

  Widget _studio(BuildContext context, AppLocalizations l) {
    final theme = Theme.of(context);
    final space = context.tokens.space;
    final muted = theme.colorScheme.onSurfaceVariant;
    Widget field(bool sender) => TextField(
      key: ValueKey(sender ? 'shareSender' : 'shareRecipient'),
      controller: sender ? _from : _to,
      enabled: widget.enabled,
      enableSuggestions: false,
      autocorrect: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      textInputAction: sender ? TextInputAction.done : TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.deny(
          RegExp(r"[^\p{L}\p{M} ’'.\-‌‍]", unicode: true),
        ),
        LengthLimitingTextInputFormatter(32),
      ],
      decoration: InputDecoration(
        labelText: sender ? l.cardsSender : l.cardsRecipient,
        hintText: l.cardsOptional,
        prefixIcon: Icon(sender ? Icons.draw_outlined : Icons.person_outline),
        border: const OutlineInputBorder(),
      ),
      onChanged: (value) {
        if (sender) {
          _edited = true;
          if (_failed) setState(() => _failed = false);
          unawaited(_save(value.trim()));
        }
        _notify();
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!widget.allowRecipient)
          field(true)
        else
          // To and from share a line where both labels fit.
          LayoutBuilder(
            builder: (context, box) {
              final beside =
                  box.maxWidth >=
                  320 * MediaQuery.textScalerOf(context).scale(10) / 10;
              return Flex(
                direction: beside ? Axis.horizontal : Axis.vertical,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    flex: beside ? 1 : 0,
                    fit: beside ? FlexFit.tight : FlexFit.loose,
                    child: field(false),
                  ),
                  SizedBox(width: space.xs, height: beside ? 0 : space.sm),
                  Flexible(
                    flex: beside ? 1 : 0,
                    fit: beside ? FlexFit.tight : FlexFit.loose,
                    child: field(true),
                  ),
                ],
              );
            },
          ),
        if (_failed)
          Row(
            children: [
              Expanded(
                child: Semantics(liveRegion: true, child: Text(l.cardsClearFailed)),
              ),
              TextButton(
                onPressed: widget.enabled ? () => _save('') : null,
                child: Text(l.retry),
              ),
            ],
          ),
        SizedBox(height: space.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(top: space.xxs / 2),
              child: Icon(Icons.lock_outline, size: 14, color: muted),
            ),
            SizedBox(width: space.xs),
            Expanded(
              child: Text(
                l.cardsNamesNote,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
