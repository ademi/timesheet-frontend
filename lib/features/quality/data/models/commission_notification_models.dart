// NDIS Commission notification log (`/v1/quality/commission-notifications`)
// — FE-5.4(b) / G20.

import 'quality_json.dart';

/// `notification_type` values accepted by the API.
abstract final class CommissionNotificationType {
  CommissionNotificationType._();

  static const ownershipChange = 'ownership_change';
  static const keyPersonnel = 'key_personnel';
  static const reportableIncident = 'reportable_incident';
  static const rpMonthly = 'rp_monthly';
  static const registrationChange = 'registration_change';
  static const other = 'other';

  static const all = <String>[
    ownershipChange,
    keyPersonnel,
    reportableIncident,
    rpMonthly,
    registrationChange,
    other,
  ];

  static String label(String type) {
    switch (type) {
      case ownershipChange:
        return 'Ownership change';
      case keyPersonnel:
        return 'Key personnel change';
      case reportableIncident:
        return 'Reportable incident';
      case rpMonthly:
        return 'Restrictive practices (monthly)';
      case registrationChange:
        return 'Registration change';
      case other:
        return 'Other';
      default:
        return type;
    }
  }
}

class CommissionNotificationOut {
  const CommissionNotificationOut({
    required this.id,
    required this.notificationType,
    required this.createdAt,
    required this.updatedAt,
    this.eventDate,
    this.notifiedAt,
    this.commissionReference,
    this.summary,
    this.linkedEntityType,
    this.linkedEntityId,
    this.documentId,
  });

  final String id;
  final String notificationType;
  final DateTime? eventDate;
  final DateTime? notifiedAt;
  final String? commissionReference;
  final String? summary;
  final String? linkedEntityType;
  final String? linkedEntityId;
  final String? documentId;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get typeLabel => CommissionNotificationType.label(notificationType);

  /// Event logged but not yet lodged with the Commission.
  bool get isPendingLodgement => notifiedAt == null;

  factory CommissionNotificationOut.fromJson(Map<String, dynamic> json) {
    final created = qjDateOr(json['created_at'], qjEpoch);
    return CommissionNotificationOut(
      id: json['id'].toString(),
      notificationType:
          json['notification_type']?.toString() ??
          CommissionNotificationType.other,
      eventDate: qjDate(json['event_date']),
      notifiedAt: qjDate(json['notified_at']),
      commissionReference: qjString(json['commission_reference']),
      summary: qjString(json['summary']),
      linkedEntityType: qjString(json['linked_entity_type']),
      linkedEntityId: qjString(json['linked_entity_id']),
      documentId: qjString(json['document_id']),
      createdAt: created,
      updatedAt: qjDateOr(json['updated_at'], created),
    );
  }
}

abstract final class CommissionNotificationRequests {
  CommissionNotificationRequests._();

  static Map<String, dynamic> create({
    required String notificationType,
    DateTime? eventDate,
    DateTime? notifiedAt,
    String? commissionReference,
    String? summary,
    String? linkedEntityType,
    String? linkedEntityId,
    String? documentId,
  }) => {
    'notification_type': notificationType,
    if (eventDate != null) 'event_date': qjIsoDate(eventDate),
    if (notifiedAt != null) 'notified_at': notifiedAt.toUtc().toIso8601String(),
    if (qjTrimmed(commissionReference) != null)
      'commission_reference': qjTrimmed(commissionReference),
    if (qjTrimmed(summary) != null) 'summary': qjTrimmed(summary),
    if (qjTrimmed(linkedEntityType) != null)
      'linked_entity_type': qjTrimmed(linkedEntityType),
    if (qjTrimmed(linkedEntityId) != null)
      'linked_entity_id': qjTrimmed(linkedEntityId),
    if (documentId != null && documentId.isNotEmpty) 'document_id': documentId,
  };

  /// PATCH: mark as lodged with the Commission.
  static Map<String, dynamic> markNotified({
    required DateTime notifiedAt,
    String? commissionReference,
  }) => {
    'notified_at': notifiedAt.toUtc().toIso8601String(),
    if (qjTrimmed(commissionReference) != null)
      'commission_reference': qjTrimmed(commissionReference),
  };
}
