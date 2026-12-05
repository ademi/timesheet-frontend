import 'package:url_launcher/url_launcher.dart';

import '../../../app/data/models/document/document_models.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/network/rate_limit.dart';
import '../../quality/data/models/document_owner_types.dart';
import 'datasources/documents_remote_datasource.dart';

/// Upload → finalize → poll scan; signed URL vs `/content` proxy (design §6.4).
class DocumentPipeline {
  DocumentPipeline({required DocumentsRemoteDataSource remote})
    : _remote = remote;

  final DocumentsRemoteDataSource _remote;

  Future<DocumentOut> uploadEvidence({
    required UploadUrlRequest request,
    required List<int> bytes,
    String? credentialId,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final upload = await _remote.createUploadUrl(request);
    await _remote.uploadBytes(
      documentId: upload.documentId,
      uploadUrl: upload.uploadUrl,
      contentType: request.contentType,
      bytes: bytes,
      onSendProgress: onSendProgress,
    );
    return _remote.finalize(
      documentId: upload.documentId,
      credentialId: credentialId,
    );
  }

  /// Poll until scan is `clean` or `blocked` (or timeout).
  Future<DocumentOut> pollScanStatus({
    required String documentId,
    required String ownerType,
    required String ownerId,
    Duration interval = const Duration(seconds: 2),
    int maxAttempts = 30,
  }) async {
    DocumentOut? last;
    for (var i = 0; i < maxAttempts; i++) {
      try {
        final docs = await _remote.listDocuments(
          ownerType: ownerType,
          ownerId: ownerId,
        );
        last = null;
        for (final d in docs) {
          if (d.id == documentId) {
            last = d;
            break;
          }
        }
        if (last != null && (last.isScanClean || last.isScanBlocked)) {
          return last;
        }
        await Future<void>.delayed(interval);
      } on AppFailure catch (e) {
        if (e.statusCode == 429 || e.code == 'rate_limited') {
          final delay = effectiveRateLimitDelay(
            e.retryAfter,
            fallback: interval,
          );
          await Future<void>.delayed(delay);
          continue;
        }
        rethrow;
      }
    }
    throw const AppFailure(
      code: 'unknown',
      message: 'Document scan still pending. Refresh later.',
      presentation: AppFailurePresentation.toast,
    );
  }

  /// Prefer signed download URL; fall back to `/content` on `proxy_required`.
  ///
  /// For QMS / audit [ownerType]s, always use the authenticated content proxy
  /// so deliveries are logged server-side.
  Future<DocumentOpenResult> openDocument(
    String documentId, {
    String? ownerType,
  }) async {
    if (ownerType != null && DocumentOwnerTypes.usesContentProxy(ownerType)) {
      return openViaContentProxy(documentId);
    }
    try {
      final url = await _remote.getDownloadUrl(documentId);
      final uri = Uri.parse(url.downloadUrl);
      final ok = await _openInBrowser(uri);
      if (ok) {
        return DocumentOpenResult.signedUrl(url.downloadUrl);
      }
      final bytes = await _remote.getContentBytes(documentId);
      return DocumentOpenResult.proxyBytes(bytes);
    } on AppFailure catch (e) {
      if (!e.isProxyRequired) rethrow;
      final bytes = await _remote.getContentBytes(documentId);
      return DocumentOpenResult.proxyBytes(bytes);
    }
  }

  /// Authenticated `/content` proxy — preferred for tenant-scoped QMS docs.
  Future<DocumentOpenResult> openViaContentProxy(String documentId) async {
    final bytes = await _remote.getContentBytes(documentId);
    return DocumentOpenResult.proxyBytes(bytes);
  }

  /// Authenticated file bytes for download / in-app preview.
  Future<List<int>> fetchContentBytes(String documentId) {
    return _remote.getContentBytes(documentId);
  }

  Future<bool> _openInBrowser(Uri uri) async {
    try {
      if (await launchUrl(
        uri,
        mode: LaunchMode.platformDefault,
        webOnlyWindowName: '_blank',
      )) {
        return true;
      }
    } catch (_) {}
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<List<DocumentOut>> listEvidenceForContractor(String contractorId) {
    return _remote.listDocuments(
      ownerType: DocumentOwnerTypes.contractor,
      ownerId: contractorId,
    );
  }

  Future<List<DocumentOut>> listDocumentsForOwner({
    required String ownerType,
    required String ownerId,
  }) {
    return _remote.listDocuments(ownerType: ownerType, ownerId: ownerId);
  }
}

enum DocumentOpenMode { signedUrl, proxyBytes }

class DocumentOpenResult {
  const DocumentOpenResult._({required this.mode, this.signedUrl, this.bytes});

  factory DocumentOpenResult.signedUrl(String url) =>
      DocumentOpenResult._(mode: DocumentOpenMode.signedUrl, signedUrl: url);

  factory DocumentOpenResult.proxyBytes(List<int> bytes) =>
      DocumentOpenResult._(mode: DocumentOpenMode.proxyBytes, bytes: bytes);

  final DocumentOpenMode mode;
  final String? signedUrl;
  final List<int>? bytes;

  bool get usedProxy => mode == DocumentOpenMode.proxyBytes;
}
