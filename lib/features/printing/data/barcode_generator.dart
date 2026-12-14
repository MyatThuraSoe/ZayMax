import 'package:barcode/barcode.dart';
import 'package:uuid/uuid.dart';

class BarcodeGenerator {
  const BarcodeGenerator();

  final Uuid _uuid = const Uuid();

  String generateCode(String seed) {
    final normalized = seed
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final suffix = _uuid.v4().replaceAll('-', '').substring(0, 10);
    final code = normalized.isEmpty
        ? 'ZM-$suffix'
        : '$normalized-$suffix';
    Barcode.code128().verify(code);
    return code;
  }

  String generateSvg(String code) =>
      Barcode.code128().toSvg(code, width: 240, height: 80);
}
