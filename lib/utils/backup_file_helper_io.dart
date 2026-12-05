import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes backup bytes into an `Ortoni Wallet` subfolder and returns an [XFile].
Future<XFile> createOrtoniBackupXFile(String fileName, Uint8List bytes) async {
  final baseDir =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final exportDir = Directory('${baseDir.path}/Ortoni Wallet');
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }
  final outFile = File('${exportDir.path}/$fileName');
  await outFile.writeAsBytes(bytes, flush: true);
  return XFile(
    outFile.path,
    name: fileName,
    mimeType: 'application/json',
  );
}
