import 'dart:convert';

import 'package:flutter/services.dart';

/// The font travels with its template, including on web where file handles expire.
class TemplateFont {
  TemplateFont(this.name, this.data);
  final String name;
  final String data;

  factory TemplateFont.fromFile(String name, Uint8List bytes) {
    final header = ByteData.sublistView(bytes);
    if (bytes.length < 12 ||
        !const {
          0x00010000,
          0x4f54544f,
          0x74727565,
        }.contains(header.getUint32(0)) ||
        12 + 16 * header.getUint16(4) > bytes.length ||
        header.getUint16(4) == 0) {
      throw const FormatException('Invalid TTF or OTF');
    }
    final count = header.getUint16(4);
    final tags = <int>{};
    for (var i = 0; i < count; i++) {
      final record = 12 + i * 16;
      tags.add(header.getUint32(record));
      if (header.getUint32(record + 8) + header.getUint32(record + 12) >
          bytes.length) {
        throw const FormatException('Invalid font table');
      }
    }
    // A usable OpenType font needs a character map and a font header.
    if (!tags.contains(0x636d6170) || !tags.contains(0x68656164)) {
      throw const FormatException('Incomplete font');
    }
    return TemplateFont(name, base64Encode(bytes));
  }

  static final _fonts = <String, ({String family, Future<void> ready})>{};

  String? get family => _fonts[data]?.family;
  Future<void> load() async {
    final known = _fonts[data];
    if (known != null) return known.ready;
    final family = 'StudioFont${_nextFamily++}';
    final bytes = base64Decode(data);
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    final ready = loader.load().catchError((Object error) {
      _fonts.remove(data);
      throw error;
    });
    _fonts[data] = (family: family, ready: ready);
    return ready;
  }

  static int _nextFamily = 1;
  Map<String, String> toJson() => {'name': name, 'data': data};
}
