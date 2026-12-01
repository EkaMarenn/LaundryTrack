import 'dart:convert';
import 'dart:io' as io;

Future<void> downloadCsv(String filename, String content) async {
  // Fallback: write to a temp file.
  final dir = io.Directory.systemTemp;
  final file = io.File('${dir.path}/$filename');
  await file.writeAsBytes(utf8.encode(content), flush: true);
}
