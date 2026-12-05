/// Payroll rates + payment batch DTOs (design §6.10).
class RateBands {
  const RateBands({
    required this.base,
    this.evening,
    this.night,
    this.saturday,
    this.sunday,
    this.publicHoliday,
  });

  final double base;
  final double? evening;
  final double? night;
  final double? saturday;
  final double? sunday;
  final double? publicHoliday;

  factory RateBands.fromJson(Map<String, dynamic> json) {
    double? n(Object? v) => v == null ? null : (v as num).toDouble();
    return RateBands(
      base:
          (json['base'] as num?)?.toDouble() ??
          (json['hourly_rate'] as num?)?.toDouble() ??
          0,
      evening: n(json['evening']),
      night: n(json['night']),
      saturday: n(json['saturday']),
      sunday: n(json['sunday']),
      publicHoliday: n(json['public_holiday']),
    );
  }

  Map<String, dynamic> toJson() => {
    'base': base,
    if (evening != null) 'evening': evening,
    if (night != null) 'night': night,
    if (saturday != null) 'saturday': saturday,
    if (sunday != null) 'sunday': sunday,
    if (publicHoliday != null) 'public_holiday': publicHoliday,
  };
}

class EngagementRateOut {
  const EngagementRateOut({
    required this.id,
    required this.engagementId,
    required this.effectiveFrom,
    required this.currencyCode,
    required this.bands,
    this.effectiveTo,
    this.eveningStart,
    this.eveningEnd,
    this.nightStart,
    this.nightEnd,
    this.hourlyRate,
  });

  final String id;
  final String engagementId;
  final String effectiveFrom;
  final String? effectiveTo;
  final String currencyCode;
  final RateBands bands;
  final String? eveningStart;
  final String? eveningEnd;
  final String? nightStart;
  final String? nightEnd;

  /// Legacy single-rate field when bands absent.
  final double? hourlyRate;

  double get displayBase => bands.base > 0 ? bands.base : (hourlyRate ?? 0);

  factory EngagementRateOut.fromJson(Map<String, dynamic> json) {
    final bandsRaw = json['bands'];
    final RateBands bands;
    if (bandsRaw is Map) {
      bands = RateBands.fromJson(Map<String, dynamic>.from(bandsRaw));
    } else {
      bands = RateBands(base: (json['hourly_rate'] as num?)?.toDouble() ?? 0);
    }
    return EngagementRateOut(
      id: json['id'].toString(),
      engagementId: (json['engagement_id'] ?? '').toString(),
      effectiveFrom: _dateOnly(json['effective_from']),
      effectiveTo:
          json['effective_to'] != null ? _dateOnly(json['effective_to']) : null,
      currencyCode: json['currency_code'] as String? ?? 'AUD',
      bands: bands,
      eveningStart: json['evening_start']?.toString(),
      eveningEnd: json['evening_end']?.toString(),
      nightStart: json['night_start']?.toString(),
      nightEnd: json['night_end']?.toString(),
      hourlyRate: (json['hourly_rate'] as num?)?.toDouble(),
    );
  }

  static String _dateOnly(Object? raw) {
    final s = raw?.toString() ?? '';
    return s.length >= 10 ? s.substring(0, 10) : s;
  }
}

class EngagementRateCreateRequest {
  const EngagementRateCreateRequest({
    required this.effectiveFrom,
    required this.bands,
    this.effectiveTo,
    this.currencyCode = 'AUD',
    this.eveningStart = '18:00:00',
    this.eveningEnd = '22:00:00',
    this.nightStart = '22:00:00',
    this.nightEnd = '06:00:00',
  });

  final String effectiveFrom;
  final String? effectiveTo;
  final String currencyCode;
  final RateBands bands;
  final String eveningStart;
  final String eveningEnd;
  final String nightStart;
  final String nightEnd;

  /// Sends bands + `hourly_rate` (= base) for wiring-guide compatibility.
  Map<String, dynamic> toJson() => {
    'effective_from': effectiveFrom,
    if (effectiveTo != null) 'effective_to': effectiveTo,
    'currency_code': currencyCode,
    'hourly_rate': bands.base,
    'bands': bands.toJson(),
    'evening_start': eveningStart,
    'evening_end': eveningEnd,
    'night_start': nightStart,
    'night_end': nightEnd,
  };
}

class PaymentBatchLineOut {
  const PaymentBatchLineOut({
    required this.visitId,
    required this.contractorId,
    required this.hours,
    required this.rate,
    required this.amount,
    this.bandBreakdown = const {},
    this.contractorName,
    this.clientName,
    this.locationLabel,
  });

  final String visitId;
  final String contractorId;
  final double hours;
  final double rate;
  final double amount;
  final Map<String, dynamic> bandBreakdown;
  final String? contractorName;
  final String? clientName;
  final String? locationLabel;

  /// Human-readable line title — contractor name when known.
  String get displayLabel {
    final name = contractorName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final short =
        visitId.length <= 8 ? visitId : visitId.substring(0, 8);
    return 'Visit $short…';
  }

  PaymentBatchLineOut copyWith({
    String? visitId,
    String? contractorId,
    double? hours,
    double? rate,
    double? amount,
    Map<String, dynamic>? bandBreakdown,
    String? contractorName,
    String? clientName,
    String? locationLabel,
  }) {
    return PaymentBatchLineOut(
      visitId: visitId ?? this.visitId,
      contractorId: contractorId ?? this.contractorId,
      hours: hours ?? this.hours,
      rate: rate ?? this.rate,
      amount: amount ?? this.amount,
      bandBreakdown: bandBreakdown ?? this.bandBreakdown,
      contractorName: contractorName ?? this.contractorName,
      clientName: clientName ?? this.clientName,
      locationLabel: locationLabel ?? this.locationLabel,
    );
  }

  factory PaymentBatchLineOut.fromJson(Map<String, dynamic> json) {
    final breakdown = json['band_breakdown'];
    return PaymentBatchLineOut(
      visitId: json['visit_id'].toString(),
      contractorId: json['contractor_id'].toString(),
      hours: (json['hours'] as num?)?.toDouble() ?? 0,
      rate: (json['rate'] as num?)?.toDouble() ?? 0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      bandBreakdown:
          breakdown is Map ? Map<String, dynamic>.from(breakdown) : const {},
      contractorName: json['contractor_name'] as String?,
      clientName: json['client_name'] as String?,
      locationLabel:
          (json['location_label'] as String?) ??
          (json['location_name'] as String?),
    );
  }
}

class PaymentBatchOut {
  const PaymentBatchOut({
    required this.id,
    required this.tenantId,
    required this.status,
    required this.currencyCode,
    required this.totalAmount,
    required this.createdAt,
    required this.updatedAt,
    this.periodLabel,
    this.postedAt,
    this.lines = const [],
    this.xeroExportStatus = 'not_sent',
    this.xeroExportedAt,
    this.xeroExternalIds = const [],
    this.xeroLastError,
  });

  final String id;
  final String tenantId;
  final String status; // draft | posted | void
  final String? periodLabel;
  final String currencyCode;
  final double totalAmount;
  final DateTime? postedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<PaymentBatchLineOut> lines;

  /// `not_sent` | `sent` | `failed` (optional Xero export; defaults not_sent).
  final String xeroExportStatus;
  final DateTime? xeroExportedAt;
  final List<Map<String, dynamic>> xeroExternalIds;
  final String? xeroLastError;

  bool get isDraft => status == 'draft';
  bool get isPosted => status == 'posted';
  bool get isVoid => status == 'void' || status == 'voided';

  bool get xeroNotSent => xeroExportStatus == 'not_sent';
  bool get xeroSent => xeroExportStatus == 'sent';
  bool get xeroFailed => xeroExportStatus == 'failed';

  PaymentBatchOut copyWith({
    String? id,
    String? tenantId,
    String? status,
    String? periodLabel,
    String? currencyCode,
    double? totalAmount,
    DateTime? postedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<PaymentBatchLineOut>? lines,
    String? xeroExportStatus,
    DateTime? xeroExportedAt,
    List<Map<String, dynamic>>? xeroExternalIds,
    String? xeroLastError,
    bool clearXeroLastError = false,
  }) {
    return PaymentBatchOut(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      status: status ?? this.status,
      periodLabel: periodLabel ?? this.periodLabel,
      currencyCode: currencyCode ?? this.currencyCode,
      totalAmount: totalAmount ?? this.totalAmount,
      postedAt: postedAt ?? this.postedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lines: lines ?? this.lines,
      xeroExportStatus: xeroExportStatus ?? this.xeroExportStatus,
      xeroExportedAt: xeroExportedAt ?? this.xeroExportedAt,
      xeroExternalIds: xeroExternalIds ?? this.xeroExternalIds,
      xeroLastError:
          clearXeroLastError
              ? null
              : (xeroLastError ?? this.xeroLastError),
    );
  }

  factory PaymentBatchOut.fromJson(Map<String, dynamic> json) {
    final linesRaw = json['lines'];
    final externalRaw = json['xero_external_ids'];
    return PaymentBatchOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      status: json['status'] as String? ?? 'draft',
      periodLabel: json['period_label'] as String?,
      currencyCode: json['currency_code'] as String? ?? 'AUD',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      postedAt:
          json['posted_at'] != null
              ? DateTime.tryParse(json['posted_at'].toString())
              : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      lines:
          linesRaw is List
              ? linesRaw
                  .whereType<Map>()
                  .map(
                    (e) => PaymentBatchLineOut.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const [],
      xeroExportStatus: json['xero_export_status'] as String? ?? 'not_sent',
      xeroExportedAt:
          json['xero_exported_at'] != null
              ? DateTime.tryParse(json['xero_exported_at'].toString())
              : null,
      xeroExternalIds:
          externalRaw is List
              ? externalRaw
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList(growable: false)
              : const [],
      xeroLastError: json['xero_last_error'] as String?,
    );
  }
}

class PaymentBatchCreateRequest {
  const PaymentBatchCreateRequest({
    required this.visitIds,
    this.periodLabel,
    this.currencyCode = 'AUD',
  });

  final List<String> visitIds;
  final String? periodLabel;
  final String currencyCode;

  Map<String, dynamic> toJson() => {
    'visit_ids': visitIds,
    if (periodLabel != null && periodLabel!.isNotEmpty)
      'period_label': periodLabel,
    'currency_code': currencyCode,
  };
}

class TenantSettingsOut {
  const TenantSettingsOut({
    required this.id,
    this.name,
    this.timezone,
    this.publicHolidayJurisdiction,
    this.geofenceOutsidePolicy = 'soft',
    this.providerAbn,
    this.ndisProviderRegistrationStatus = 'registered',
    this.defaultProgressNoteTemplateId,
    this.ndisRegistrationNumber,
    this.ndisAuditType,
    this.registrationStartDate,
    this.registrationExpiryDate,
    this.midtermAuditDueDate,
    this.recertificationDueDate,
    this.approvedAuditorName,
    this.registeredGroups = const [],
  });

  final String id;
  final String? name;
  final String? timezone;
  final String? publicHolidayJurisdiction;
  /// soft = allow outside punch + exception; hard = 400 geofence_rejected.
  final String geofenceOutsidePolicy;
  final String? providerAbn;
  /// registered | unregistered — unregistered ⇒ 0.9× ceilings from 2027-01-01.
  final String ndisProviderRegistrationStatus;
  /// Org-wide default progress-note template (A8-X2 / A5 resolver).
  final String? defaultProgressNoteTemplateId;
  final String? ndisRegistrationNumber;
  /// verification | certification
  final String? ndisAuditType;
  final DateTime? registrationStartDate;
  final DateTime? registrationExpiryDate;
  final DateTime? midtermAuditDueDate;
  final DateTime? recertificationDueDate;
  final String? approvedAuditorName;
  final List<String> registeredGroups;

  factory TenantSettingsOut.fromJson(Map<String, dynamic> json) {
    final reg =
        (json['ndis_provider_registration_status'] as String?)
            ?.trim()
            .toLowerCase();
    DateTime? parseDate(Object? raw) {
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString());
    }

    final auditType = (json['ndis_audit_type'] as String?)?.trim().toLowerCase();
    final groupsRaw = json['registered_groups'];
    final groups = <String>[];
    if (groupsRaw is List) {
      for (final g in groupsRaw) {
        final s = g?.toString().trim() ?? '';
        if (s.isNotEmpty) groups.add(s);
      }
    }

    return TenantSettingsOut(
      id: json['id'].toString(),
      name: json['name'] as String? ?? json['display_name'] as String?,
      timezone: json['timezone'] as String?,
      publicHolidayJurisdiction: json['public_holiday_jurisdiction'] as String?,
      geofenceOutsidePolicy:
          (json['geofence_outside_policy'] as String?)?.trim().toLowerCase() ==
                  'hard'
              ? 'hard'
              : 'soft',
      providerAbn: json['provider_abn'] as String?,
      ndisProviderRegistrationStatus:
          reg == 'unregistered' ? 'unregistered' : 'registered',
      defaultProgressNoteTemplateId:
          json['default_progress_note_template_id']?.toString(),
      ndisRegistrationNumber: json['ndis_registration_number']?.toString(),
      ndisAuditType: auditType == 'verification' || auditType == 'certification'
          ? auditType
          : null,
      registrationStartDate: parseDate(json['registration_start_date']),
      registrationExpiryDate: parseDate(json['registration_expiry_date']),
      midtermAuditDueDate: parseDate(json['midterm_audit_due_date']),
      recertificationDueDate: parseDate(json['recertification_due_date']),
      approvedAuditorName: json['approved_auditor_name']?.toString(),
      registeredGroups: groups,
    );
  }
}
