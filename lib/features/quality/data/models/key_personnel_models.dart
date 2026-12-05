// Key personnel suitability register (`/v1/tenants/current/key-personnel`)
// — FE-5.4(c) / G20.

import 'quality_json.dart';

class KeyPersonnelOut {
  const KeyPersonnelOut({
    required this.id,
    required this.fullName,
    required this.createdAt,
    required this.updatedAt,
    this.roleTitle,
    this.startDate,
    this.endDate,
    this.workerScreeningRef,
    this.suitabilityCheckedAt,
    this.conflictDeclaredAt,
  });

  final String id;
  final String fullName;
  final String? roleTitle;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? workerScreeningRef;
  final DateTime? suitabilityCheckedAt;
  final DateTime? conflictDeclaredAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Still in the role (no end date, or end date today / later).
  bool isCurrent({DateTime? now}) {
    final e = endDate;
    if (e == null) return true;
    final n = (now ?? DateTime.now()).toLocal();
    final today = DateTime(n.year, n.month, n.day);
    final d = e.toLocal();
    return !DateTime(d.year, d.month, d.day).isBefore(today);
  }

  /// Suitability check or conflict declaration not yet recorded.
  bool get hasGaps =>
      suitabilityCheckedAt == null || conflictDeclaredAt == null;

  factory KeyPersonnelOut.fromJson(Map<String, dynamic> json) {
    final created = qjDateOr(json['created_at'], qjEpoch);
    return KeyPersonnelOut(
      id: json['id'].toString(),
      fullName: json['full_name']?.toString() ?? json['name']?.toString() ?? '',
      roleTitle: qjString(json['role_title']),
      startDate: qjDate(json['start_date']),
      endDate: qjDate(json['end_date']),
      workerScreeningRef: qjString(json['worker_screening_ref']),
      suitabilityCheckedAt: qjDate(json['suitability_checked_at']),
      conflictDeclaredAt: qjDate(json['conflict_declared_at']),
      createdAt: created,
      updatedAt: qjDateOr(json['updated_at'], created),
    );
  }
}

abstract final class KeyPersonnelRequests {
  KeyPersonnelRequests._();

  static Map<String, dynamic> create({
    required String fullName,
    String? roleTitle,
    DateTime? startDate,
    DateTime? endDate,
    String? workerScreeningRef,
    DateTime? suitabilityCheckedAt,
    DateTime? conflictDeclaredAt,
  }) => {
    'full_name': fullName.trim(),
    if (qjTrimmed(roleTitle) != null) 'role_title': qjTrimmed(roleTitle),
    if (startDate != null) 'start_date': qjIsoDate(startDate),
    if (endDate != null) 'end_date': qjIsoDate(endDate),
    if (qjTrimmed(workerScreeningRef) != null)
      'worker_screening_ref': qjTrimmed(workerScreeningRef),
    if (suitabilityCheckedAt != null)
      'suitability_checked_at': qjIsoDate(suitabilityCheckedAt),
    if (conflictDeclaredAt != null)
      'conflict_declared_at': qjIsoDate(conflictDeclaredAt),
  };

  /// PATCH body — `null` dates clear the field.
  static Map<String, dynamic> patch({
    String? fullName,
    String? roleTitle,
    String? workerScreeningRef,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? suitabilityCheckedAt,
    DateTime? conflictDeclaredAt,
    bool clearEndDate = false,
  }) => {
    if (qjTrimmed(fullName) != null) 'full_name': qjTrimmed(fullName),
    if (roleTitle != null) 'role_title': qjTrimmed(roleTitle),
    if (workerScreeningRef != null)
      'worker_screening_ref': qjTrimmed(workerScreeningRef),
    if (startDate != null) 'start_date': qjIsoDate(startDate),
    if (endDate != null) 'end_date': qjIsoDate(endDate),
    if (clearEndDate) 'end_date': null,
    if (suitabilityCheckedAt != null)
      'suitability_checked_at': qjIsoDate(suitabilityCheckedAt),
    if (conflictDeclaredAt != null)
      'conflict_declared_at': qjIsoDate(conflictDeclaredAt),
  };
}
