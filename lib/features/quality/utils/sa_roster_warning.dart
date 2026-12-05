/// G13 — roster/publish warnings for participants without an active signed
/// Service Agreement. Soft warn mode returns `sa_missing:{client_id}` codes on
/// `ShiftOut.warnings`; hard mode returns `service_agreement_missing` (409).
library;

const String saMissingWarningPrefix = 'sa_missing:';

const String saGateOverrideTitle = 'No active signed Service Agreement';

/// Safe wording — never "audit-proof" / "NDIS compliant".
const String saMissingBannerTitle = 'Service Agreement not signed';

const String saMissingBannerBody =
    'No active signed Service Agreement for participant(s) on this shift — '
    'records commonly sampled during NDIS audits.';

bool isSaMissingWarning(String warning) =>
    warning.trim().startsWith(saMissingWarningPrefix);

/// Returns only `sa_missing:*` codes (order preserved, de-duplicated).
List<String> filterSaMissingWarnings(Iterable<String> warnings) {
  final seen = <String>{};
  final out = <String>[];
  for (final w in warnings) {
    final t = w.trim();
    if (!isSaMissingWarning(t)) continue;
    if (seen.add(t)) out.add(t);
  }
  return out;
}

/// Client id after the `sa_missing:` prefix, or null when empty / not an SA code.
String? saMissingClientId(String warning) {
  final t = warning.trim();
  if (!t.startsWith(saMissingWarningPrefix)) return null;
  final id = t.substring(saMissingWarningPrefix.length).trim();
  return id.isEmpty ? null : id;
}

/// Distinct client ids referenced by `sa_missing:*` warnings.
List<String> saMissingClientIds(Iterable<String> warnings) {
  final ids = <String>[];
  for (final w in filterSaMissingWarnings(warnings)) {
    final id = saMissingClientId(w);
    if (id != null && !ids.contains(id)) ids.add(id);
  }
  return ids;
}

/// Human line for one participant (uses [nameFor] when available).
String saMissingParticipantLine(
  String warning, {
  String? Function(String clientId)? nameFor,
}) {
  final id = saMissingClientId(warning);
  if (id == null) return 'Participant';
  final name = nameFor?.call(id);
  if (name != null && name.trim().isNotEmpty) return name.trim();
  return 'Participant $id';
}

/// Merge gate-time and shift-level warnings into a unique `sa_missing:*` list.
List<String> mergeSaMissingWarnings(
  Iterable<String> a, [
  Iterable<String> b = const [],
]) => filterSaMissingWarnings([...a, ...b]);
