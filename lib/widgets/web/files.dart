import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../t.dart';
import '../fa.dart';
import '../icons.dart';
import '../order_card.dart' show SheetBox;
import '../ui.dart';

/// Веб беттің файл сұрағаны (input type=file)
class FileAsk {
  /// accept: 'image/*', '.pdf', 'application/pdf' сияқты
  final List<String> types;
  final bool camera, many;
  const FileAsk(this.types, {this.camera = false, this.many = false});

  static const _img = ['.jpg', '.jpeg', '.png', '.webp', '.heic', '.gif'];
  static bool _isImage(String t) => t.startsWith('image/') || _img.contains(t);
  List<String> get _list => [for (final t in types) for (final x in t.split(',')) if (x.trim().isNotEmpty) x.trim().toLowerCase()];
  bool get images => _list.isEmpty || _list.any(_isImage);
  bool get files => _list.isEmpty || _list.any((t) => !_isImage(t));
}

/// Android-та файл таңдау терезесін программа өзі ашады (iPhone-да жүйенің өзі шығарады): Камера, Галерея, Файл
Future<List<String>> pickFiles(BuildContext context, FileAsk ask) async {
  var from = ask.camera && ask.images
      ? 'cam'
      : ask.images
          ? await showSheet<String>(
              context,
              (ctx) => SheetBox(title: tw('Қайдан аламыз?', 'Откуда взять?', 'Choose a source', 'Qayerdan olamiz?', 'Кайдан алабыз?'), children: [
                for (final (k, i, s) in [
                  ('cam', 'camera', tw('Камера', 'Камера', 'Camera', 'Kamera', 'Камера')),
                  ('gal', 'image', tw('Галерея', 'Галерея', 'Gallery', 'Galereya', 'Галерея')),
                  if (ask.files) ('file', 'folder', tw('Файл', 'Файл', 'File', 'Fayl', 'Файл')),
                ])
                  ListTile(
                    minTileHeight: 54,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: Ico(berikIcons[i]!, size: 21),
                    title: Text(s, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    onTap: () => Navigator.pop(ctx, k),
                  ),
              ]),
            )
          : 'file';
  final p = ImagePicker();
  final l = switch (from) {
    'cam' => [await p.pickImage(source: ImageSource.camera, maxWidth: 2600, maxHeight: 2600, imageQuality: 90)],
    'gal' => ask.many ? await p.pickMultiImage() : [await p.pickImage(source: ImageSource.gallery)],
    'file' => await _files(ask),
    _ => const <XFile?>[],
  };
  return [for (final f in l) if (f != null) Uri.file(f.path).toString()];
}

Future<List<XFile?>> _files(FileAsk ask) async {
  final t = ask._list;
  final groups = [
    if (t.isNotEmpty && !t.contains('*/*'))
      XTypeGroup(extensions: [for (final x in t) if (x.startsWith('.')) x.substring(1)], mimeTypes: [for (final x in t) if (x.contains('/')) x]),
  ];
  return ask.many ? await openFiles(acceptedTypeGroups: groups) : [await openFile(acceptedTypeGroups: groups)];
}
