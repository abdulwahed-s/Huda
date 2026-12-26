import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/keys/hadith_key.dart';
import 'package:huda/core/services/active_downloads.dart';
import 'package:path_provider/path_provider.dart';

enum ShareFont {
  ruqaa('aref-ruqaa', 'ArefRuqaa', [
    'ArefRuqaa-Regular.ttf',
    'ArefRuqaa-Bold.ttf',
  ]),
  kufi('reem-kufi', 'ReemKufi', ['ReemKufi-VF.ttf']),
  messiri('el-messiri', 'ElMessiri', ['ElMessiri-VF.ttf']);

  const ShareFont(this.id, this.family, this.files);
  final String id, family;
  final List<String> files;
  String get baseUrl =>
      '$supabaseUrl/storage/v1/object/public/Quran/fonts/v1/$id';
}

/// One process-wide registration per family. A sheet owns retry policy.
/// Only the known filenames (both weights for Ruqaa) are accepted.
class ShareFontService {
  ShareFontService({
    this.directory = getApplicationSupportDirectory,
    this.fetch,
    this.download,
  });
  static final instance = ShareFontService();
  final Future<Directory> Function() directory;
  final Future<String> Function(String url)? fetch;
  final Future<void> Function(String url, File file)? download;
  final _pending = <ShareFont, Future<void>>{};
  final _loaded = <ShareFont>{};
  bool ready(ShareFont font) => _loaded.contains(font);

  Future<void> ensure(ShareFont font) {
    if (ready(font)) return Future.value();
    return _pending.putIfAbsent(
      font,
      () => _install(font).whenComplete(() {
        _pending.remove(font);
      }),
    );
  }

  Future<List<ByteData>> _verify(
    ShareFont font,
    Directory dir,
    String manifest, {
    Dio? client,
  }) async {
    final data = jsonDecode(manifest) as Map<String, dynamic>;
    final entries = data['files'] as List;
    if (data['id'] != font.id ||
        data['version'] != 1 ||
        data['family'] != font.family ||
        data['license'] != 'OFL-1.1' ||
        entries.length != font.files.length) {
      throw const FormatException('Unexpected share font manifest');
    }
    final result = <ByteData>[];
    for (final name in font.files) {
      final entry = entries.singleWhere((e) => e['file'] == name);
      final file = File('${dir.path}/$name');
      if (client != null) {
        final url = '${font.baseUrl}/$name';
        if (download != null) {
          await download!(url, file);
        } else {
          await client.download(url, file.path);
        }
      }
      if (await file.length() != entry['bytes']) {
        throw const FormatException('Font size mismatch');
      }
      final bytes = await file.readAsBytes();
      if (sha256.convert(bytes).toString() != entry['sha256']) {
        throw const FormatException('Font checksum mismatch');
      }
      result.add(ByteData.sublistView(bytes));
    }
    return result;
  }

  Future<void> _install(ShareFont font) async {
    if (kIsWeb) throw UnsupportedError('Share fonts require local storage');
    final root = await directory();
    final parent = Directory('${root.path}/share_fonts/${font.id}');
    final installed = Directory('${parent.path}/v1');
    final staging = Directory('${installed.path}.partial');
    if (await staging.exists()) await staging.delete(recursive: true);
    List<ByteData>? files;
    if (await installed.exists()) {
      try {
        files = await _verify(
          font,
          installed,
          await File('${installed.path}/manifest.json').readAsString(),
        );
      } catch (_) {
        await installed.delete(recursive: true);
      }
    }
    files ??= await ActiveDownloads.track(() async {
      final client = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      try {
        await staging.create(recursive: true);
        final url = '${font.baseUrl}/manifest.json';
        final manifest =
            await (fetch?.call(url) ??
                client
                    .get<String>(
                      url,
                      options: Options(responseType: ResponseType.plain),
                    )
                    .then((r) => r.data!));
        final verified = await _verify(font, staging, manifest, client: client);
        await File(
          '${staging.path}/manifest.json',
        ).writeAsString(manifest, flush: true);
        await staging.rename(installed.path);
        return verified;
      } finally {
        client.close();
        if (await staging.exists()) await staging.delete(recursive: true);
      }
    });
    // The static faces carry their OS/2 weights. Flutter resolves both
    // under one family, and the variable faces use the wght axis.
    final loader = FontLoader(font.family);
    for (final bytes in files!) {
      loader.addFont(Future.value(bytes));
    }
    await loader.load();
    _loaded.add(font);
  }
}
