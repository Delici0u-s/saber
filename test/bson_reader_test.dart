import 'dart:io';
import 'dart:typed_data';

import 'package:bson/bson.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/codecs/bson_reader.dart';

/// [BsonReader] reads documents exactly as [BsonCodec] does.
void main() {
  /// [a] and [b] equal, with binary data compared by its bytes.
  void expectSame(Object? a, Object? b, [String path = '']) {
    switch ((a, b)) {
      case (final Map a, final Map b):
        expect(a.keys.toList(), b.keys.toList(), reason: path);
        for (final key in a.keys) {
          expectSame(a[key], b[key], '$path.$key');
        }
      case (final List a, final List b):
        expect(a.length, b.length, reason: path);
        for (var i = 0; i < a.length; i++) {
          expectSame(a[i], b[i], '$path[$i]');
        }
      case (final BsonBinary a, final BsonBinary b):
        expect(a.byteList, b.byteList, reason: path);
      default:
        expect(a.runtimeType, b.runtimeType, reason: path);
        expect(a, b, reason: path);
    }
  }

  Uint8List serialize(Map<String, dynamic> json) =>
      BsonCodec.serialize(json).byteList;

  test('every type notes use, nested', () {
    final bytes = serialize({
      'double': 1.5,
      'negative': -3.25,
      'string': 'plain',
      'unicode': 'Grüße ✏️ 日本',
      'int': 42,
      'big': 1 << 40,
      'true': true,
      'false': false,
      'null': null,
      'binary': BsonBinary.from([1, 2, 3, 250]),
      'empty': <String, dynamic>{},
      'list': [
        1,
        'two',
        [3.0, null],
        {'four': BsonBinary.from(const <int>[])},
      ],
      'ünïcode key': 1,
    });
    expectSame(
      BsonReader.deserialize(bytes),
      BsonCodec.deserialize(BsonBinary.from(bytes)),
    );
  });

  test('other types are left to the bson package', () {
    final bytes = serialize({
      'date': DateTime.utc(2026, 12, 7),
      'id': ObjectId(),
    });
    expectSame(
      BsonReader.deserialize(bytes),
      BsonCodec.deserialize(BsonBinary.from(bytes)),
    );
  });

  test('the demo notes', () {
    final notes = Directory('test/demo_notes')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.sbn2'));
    expect(notes, isNotEmpty);
    for (final note in notes) {
      final bytes = note.readAsBytesSync();
      expectSame(
        BsonReader.deserialize(bytes),
        BsonCodec.deserialize(BsonBinary.from(bytes)),
        note.path,
      );
    }
  });
}
