import 'dart:typed_data';

import '../../../shared/utils/download_bytes.dart';

/// Typed download helper for QMS exports (PDF / ZIP / CSV) on web + mobile.
enum QualityDownloadKind { pdf, zip, csv }

extension QualityDownloadKindX on QualityDownloadKind {
  String get mimeType => switch (this) {
    QualityDownloadKind.pdf => 'application/pdf',
    QualityDownloadKind.zip => 'application/zip',
    QualityDownloadKind.csv => 'text/csv;charset=utf-8',
  };

  String ensureExtension(String filename) {
    final lower = filename.toLowerCase();
    return switch (this) {
      QualityDownloadKind.pdf when !lower.endsWith('.pdf') => '$filename.pdf',
      QualityDownloadKind.zip when !lower.endsWith('.zip') => '$filename.zip',
      QualityDownloadKind.csv when !lower.endsWith('.csv') => '$filename.csv',
      _ => filename,
    };
  }
}

Future<bool> downloadQualityFile({
  required List<int> bytes,
  required String filename,
  required QualityDownloadKind kind,
}) {
  return downloadBytesAsFile(
    bytes: bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
    filename: kind.ensureExtension(filename),
    mimeType: kind.mimeType,
  );
}
