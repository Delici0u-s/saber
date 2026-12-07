import 'dart:convert';
import 'dart:typed_data';

import 'package:bson/bson.dart';
import 'package:fixnum/fixnum.dart';

/// Reads a BSON document as [BsonCodec.deserialize] does, but much faster
/// for the types notes hold (numbers, strings, documents, arrays, binary
/// data, booleans and null): the bson package's reader does a lot of work
/// per value, which adds up over a note's many points.
///
/// A document with any other type is read with [BsonCodec.deserialize].
abstract class BsonReader {
  static Map<String, dynamic> deserialize(Uint8List bytes) {
    try {
      return _Reader(bytes).document();
    } on _Unsupported {
      return BsonCodec.deserialize(BsonBinary.from(bytes));
    }
  }
}

/// A type [BsonReader] leaves to [BsonCodec].
class _Unsupported implements Exception {
  const new();
}

class _Reader {
  new(this.bytes) : data = ByteData.sublistView(bytes), offset = 0;

  final Uint8List bytes;
  final ByteData data;
  int offset;

  // The BSON element types read here (see bsonspec.org).
  static const _typeDouble = 0x01,
      _typeString = 0x02,
      _typeDocument = 0x03,
      _typeArray = 0x04,
      _typeBinary = 0x05,
      _typeBool = 0x08,
      _typeNull = 0x0A,
      _typeInt32 = 0x10,
      _typeInt64 = 0x12;

  /// The plain binary subtype; others (e.g. UUIDs) are left to [BsonCodec].
  static const _binarySubtype = 0;

  int _int32() {
    final value = data.getInt32(offset, Endian.little);
    offset += 4;
    return value;
  }

  /// A null-terminated name.
  String _name() {
    final start = offset;
    while (bytes[offset] != 0) {
      offset++;
    }
    final name = latin1OrUtf8(start, offset);
    offset++; // the terminator
    return name;
  }

  String latin1OrUtf8(int start, int end) {
    for (var i = start; i < end; i++) {
      if (bytes[i] >= 0x80) {
        return utf8.decode(Uint8List.sublistView(bytes, start, end));
      }
    }
    return String.fromCharCodes(bytes, start, end);
  }

  Map<String, dynamic> document() {
    final end = offset + _int32() - 1; // before its terminator
    final map = <String, dynamic>{};
    while (offset < end) {
      final type = bytes[offset++];
      map[_name()] = _value(type);
    }
    offset = end + 1;
    return map;
  }

  List<dynamic> _array() {
    final end = offset + _int32() - 1;
    final list = <dynamic>[];
    while (offset < end) {
      final type = bytes[offset++];
      // An array's names are its indices, in order.
      while (bytes[offset] != 0) {
        offset++;
      }
      offset++;
      list.add(_value(type));
    }
    offset = end + 1;
    return list;
  }

  Object? _value(int type) {
    switch (type) {
      case _typeDouble:
        final value = data.getFloat64(offset, Endian.little);
        offset += 8;
        return value;
      case _typeString:
        final length = _int32();
        final value = latin1OrUtf8(offset, offset + length - 1);
        offset += length;
        return value;
      case _typeDocument:
        return document();
      case _typeArray:
        return _array();
      case _typeBinary:
        final length = _int32();
        if (bytes[offset++] != _binarySubtype) throw const _Unsupported();
        final value = BsonBinary.from(
          Uint8List.sublistView(bytes, offset, offset + length),
        );
        offset += length;
        return value;
      case _typeBool:
        return bytes[offset++] != 0;
      case _typeNull:
        return null;
      case _typeInt32:
        return _int32();
      case _typeInt64:
        // As the bson package gives it.
        final value = Int64.fromBytes(
          Uint8List.sublistView(bytes, offset, offset + 8),
        );
        offset += 8;
        return value;
      default:
        throw const _Unsupported();
    }
  }
}
