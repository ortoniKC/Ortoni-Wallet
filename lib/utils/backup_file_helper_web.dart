import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';

/// Creates an in-memory [XFile] on web platforms.
Future<XFile> createOrtoniBackupXFile(String fileName, Uint8List bytes) async {
  return XFile.fromData(
    bytes,
    name: fileName,
    mimeType: 'application/json',
  );
}
