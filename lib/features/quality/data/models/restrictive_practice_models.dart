// Restrictive practices register — Module 2A (`/v1/quality/restrictive-practices`).

import 'ndis_incident_models.dart';

enum RestrictivePracticeType {
  chemical,
  mechanical,
  physical,
  environmental,
  seclusion;

  String get apiValue => name;

  String get label => switch (this) {
    RestrictivePracticeType.chemical => 'Chemical restraint',
    RestrictivePracticeType.mechanical => 'Mechanical restraint',
    RestrictivePracticeType.physical => 'Physical restraint',
    RestrictivePracticeType.environmental => 'Environmental restraint',
    RestrictivePracticeType.seclusion => 'Seclusion',
  };

  static RestrictivePracticeType? tryParse(String? raw) {
    for (final t in RestrictivePracticeType.values) {
      if (t.apiValue == raw) return t;
    }
    return null;
  }
}

DateTime? _asDate(dynamic raw) =>
    raw == null ? null : DateTime.tryParse(raw.toString());

String? _asNonEmptyString(dynamic raw) {
  final s = raw?.toString().trim();
  if (s == null || s.isEmpty) return null;
  return s;
}

String _isoDay(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// `YYYY-MM` for the monthly Commission report query.
String restrictivePracticeReportMonth(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// Authorised practice defined against a Behaviour Support Plan.
class RestrictivePracticeOut {
  const RestrictivePracticeOut({
    required this.id,
    required this.clientId,
    required this.practiceType,
    this.tenantId = '',
    this.clientName,
    this.bspDocumentId,
    this.stateAuthorisationRef,
    this.authorisedFrom,
    this.authorisedTo,
    this.practitionerName,
    this.practitionerNdisId,
    this.status = 'active',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String tenantId;
  final String clientId;
  final String? clientName;
  final String? bspDocumentId;
  final String practiceType;
  final String? stateAuthorisationRef;
  final DateTime? authorisedFrom;
  final DateTime? authorisedTo;
  final String? practitionerName;
  final String? practitionerNdisId;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  RestrictivePracticeType? get typeEnum =>
      RestrictivePracticeType.tryParse(practiceType);

  String get typeLabel => typeEnum?.label ?? practiceType;

  bool get isActive => status == 'active';

  /// Authorisation window check (date granularity, inclusive, open-ended OK).
  bool isAuthorisedAt(DateTime at) {
    final day = DateTime(at.year, at.month, at.day);
    final from = authorisedFrom;
    final to = authorisedTo;
    if (from != null &&
        day.isBefore(DateTime(from.year, from.month, from.day))) {
      return false;
    }
    if (to != null && day.isAfter(DateTime(to.year, to.month, to.day))) {
      return false;
    }
    return true;
  }

  /// True when the authorisation end date is before today.
  bool get isExpired {
    final to = authorisedTo;
    if (to == null) return false;
    final now = DateTime.now();
    return DateTime(
      to.year,
      to.month,
      to.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  factory RestrictivePracticeOut.fromJson(Map<String, dynamic> json) {
    return RestrictivePracticeOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      clientName:
          _asNonEmptyString(json['client_name']) ??
          _asNonEmptyString(json['client_full_name']),
      bspDocumentId: _asNonEmptyString(json['bsp_document_id']),
      practiceType: json['practice_type']?.toString() ?? '',
      stateAuthorisationRef: _asNonEmptyString(json['state_authorisation_ref']),
      authorisedFrom: _asDate(json['authorised_from']),
      authorisedTo: _asDate(json['authorised_to']),
      practitionerName: _asNonEmptyString(json['practitioner_name']),
      practitionerNdisId: _asNonEmptyString(json['practitioner_ndis_id']),
      status: json['status']?.toString() ?? 'active',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  /// POST/PATCH body (null / blank optionals omitted).
  static Map<String, dynamic> toRequestBody({
    required String clientId,
    required String practiceType,
    String? stateAuthorisationRef,
    DateTime? authorisedFrom,
    DateTime? authorisedTo,
    String? practitionerName,
    String? practitionerNdisId,
    String? bspDocumentId,
    String? status,
  }) {
    String? t(String? v) {
      final s = v?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return {
      'client_id': clientId,
      'practice_type': practiceType,
      if (t(stateAuthorisationRef) != null)
        'state_authorisation_ref': t(stateAuthorisationRef),
      if (authorisedFrom != null) 'authorised_from': _isoDay(authorisedFrom),
      if (authorisedTo != null) 'authorised_to': _isoDay(authorisedTo),
      if (t(practitionerName) != null) 'practitioner_name': t(practitionerName),
      if (t(practitionerNdisId) != null)
        'practitioner_ndis_id': t(practitionerNdisId),
      if (t(bspDocumentId) != null) 'bsp_document_id': t(bspDocumentId),
      if (t(status) != null) 'status': t(status),
    };
  }
}

/// One logged use of a restrictive practice.
class RestrictivePracticeUseOut {
  const RestrictivePracticeUseOut({
    required this.id,
    required this.practiceId,
    required this.usedAt,
    required this.wasAuthorised,
    this.clientId,
    this.visitId,
    this.contractorId,
    this.durationMinutes,
    this.circumstances,
    this.deescalationTried,
    this.linkedIncidentId,
    this.createdAt,
  });

  final String id;
  final String practiceId;
  final String? clientId;
  final String? visitId;
  final String? contractorId;
  final DateTime usedAt;
  final int? durationMinutes;
  final bool wasAuthorised;
  final String? circumstances;
  final String? deescalationTried;
  final String? linkedIncidentId;
  final DateTime? createdAt;

  /// Unauthorised use with no NDIS incident yet → prompt "Create NDIS
  /// Reportable Incident" (provider decides reportability / lodges).
  bool get needsReportableIncident =>
      !wasAuthorised && (linkedIncidentId == null || linkedIncidentId!.isEmpty);

  factory RestrictivePracticeUseOut.fromJson(Map<String, dynamic> json) {
    final dur = json['duration_minutes'];
    return RestrictivePracticeUseOut(
      id: json['id'].toString(),
      practiceId: json['practice_id']?.toString() ?? '',
      clientId: _asNonEmptyString(json['client_id']),
      visitId: _asNonEmptyString(json['visit_id']),
      contractorId: _asNonEmptyString(json['contractor_id']),
      usedAt: DateTime.parse(json['used_at'].toString()),
      durationMinutes: dur is num ? dur.toInt() : int.tryParse('$dur'),
      wasAuthorised: json['was_authorised'] as bool? ?? true,
      circumstances: _asNonEmptyString(json['circumstances']),
      deescalationTried: _asNonEmptyString(json['deescalation_tried']),
      linkedIncidentId: _asNonEmptyString(json['linked_incident_id']),
      createdAt: _asDate(json['created_at']),
    );
  }

  /// POST body. [wasAuthorised] omitted → API derives it from the auth window.
  static Map<String, dynamic> toRequestBody({
    required DateTime usedAt,
    int? durationMinutes,
    bool? wasAuthorised,
    String? circumstances,
    String? deescalationTried,
    String? visitId,
    String? contractorId,
    String? clientId,
  }) {
    String? t(String? v) {
      final s = v?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return {
      'used_at': usedAt.toUtc().toIso8601String(),
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (wasAuthorised != null) 'was_authorised': wasAuthorised,
      if (t(circumstances) != null) 'circumstances': t(circumstances),
      if (t(deescalationTried) != null)
        'deescalation_tried': t(deescalationTried),
      if (t(visitId) != null) 'visit_id': t(visitId),
      if (t(contractorId) != null) 'contractor_id': t(contractorId),
      if (t(clientId) != null) 'client_id': t(clientId),
    };
  }
}

/// Builds the NDIS incident prefill for an unauthorised restrictive practice.
///
/// Consumed by `NdisIncidentsController.pendingCreateIncident`; category is
/// always `unauthorised_rp`.
NdisIncidentPrefill buildUnauthorisedRpIncidentPrefill({
  required RestrictivePracticeOut practice,
  required RestrictivePracticeUseOut use,
}) {
  final clientLabel = practice.clientName ?? 'participant';
  final duration =
      use.durationMinutes != null ? ' for ${use.durationMinutes} min' : '';
  final lines = <String>[
    'Unauthorised restrictive practice (${practice.typeLabel}) used with '
        '$clientLabel$duration.',
    if (use.circumstances != null) 'Circumstances: ${use.circumstances}',
    if (use.deescalationTried != null)
      'De-escalation tried: ${use.deescalationTried}',
    if (practice.stateAuthorisationRef != null)
      'State/territory authorisation ref: ${practice.stateAuthorisationRef}',
  ];
  return NdisIncidentPrefill(
    category: NdisIncidentCategory.unauthorisedRp.apiValue,
    title: 'Unauthorised restrictive practice: ${practice.typeLabel}',
    description: lines.join('\n'),
    occurredAt: use.usedAt,
    becameAwareAt: DateTime.now(),
    isReportable: true,
    participantIds: [
      if ((use.clientId ?? practice.clientId).isNotEmpty)
        use.clientId ?? practice.clientId,
    ],
    visitId: use.visitId,
    sourceUseId: use.id,
  );
}
