// Point-in-time credential eligibility (`eligibility-as-of` + visit summary).

class EligibilityRequirementAsOf {
  const EligibilityRequirementAsOf({
    required this.category,
    required this.reason,
    this.credentialId,
    this.message,
  });

  final String category;
  final String reason;
  final String? credentialId;
  final String? message;

  factory EligibilityRequirementAsOf.fromJson(Map<String, dynamic> json) {
    return EligibilityRequirementAsOf(
      category: json['category']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      credentialId: json['credential_id']?.toString(),
      message: json['message']?.toString(),
    );
  }

  bool get isSatisfied => reason == 'satisfied';
}

class CredentialOnDateOut {
  const CredentialOnDateOut({
    required this.credentialId,
    required this.credentialType,
    required this.statusOnDate,
    this.issuedOn,
    this.expiresOn,
  });

  final String credentialId;
  final String credentialType;
  final String statusOnDate;
  final DateTime? issuedOn;
  final DateTime? expiresOn;

  factory CredentialOnDateOut.fromJson(Map<String, dynamic> json) {
    return CredentialOnDateOut(
      credentialId: json['credential_id']?.toString() ?? '',
      credentialType: json['credential_type']?.toString() ?? '',
      statusOnDate: json['status_on_date']?.toString() ?? '',
      issuedOn:
          json['issued_on'] != null
              ? DateTime.tryParse(json['issued_on'].toString())
              : null,
      expiresOn:
          json['expires_on'] != null
              ? DateTime.tryParse(json['expires_on'].toString())
              : null,
    );
  }
}

class EligibilityAsOfOut {
  const EligibilityAsOfOut({
    required this.contractorId,
    required this.engagementId,
    required this.asOf,
    required this.ok,
    this.requirements = const [],
    this.credentialsConsidered = const [],
    this.basis = const [],
  });

  final String contractorId;
  final String engagementId;
  final DateTime asOf;
  final bool ok;
  final List<EligibilityRequirementAsOf> requirements;
  final List<CredentialOnDateOut> credentialsConsidered;
  final List<String> basis;

  factory EligibilityAsOfOut.fromJson(Map<String, dynamic> json) {
    List<T> mapList<T>(Object? raw, T Function(Map<String, dynamic>) map) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => map(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }

    final asOfRaw = json['as_of']?.toString() ?? '';
    return EligibilityAsOfOut(
      contractorId: json['contractor_id']?.toString() ?? '',
      engagementId: json['engagement_id']?.toString() ?? '',
      asOf:
          DateTime.tryParse(asOfRaw) ?? DateTime.parse('${asOfRaw}T00:00:00Z'),
      ok: json['ok'] == true,
      requirements: mapList(
        json['requirements'],
        EligibilityRequirementAsOf.fromJson,
      ),
      credentialsConsidered: mapList(
        json['credentials_considered'],
        CredentialOnDateOut.fromJson,
      ),
      basis:
          (json['basis'] is List)
              ? (json['basis'] as List)
                  .map((e) => e.toString())
                  .toList(growable: false)
              : const [],
    );
  }
}

class CredentialValidityOnDateOut {
  const CredentialValidityOnDateOut({
    required this.asOf,
    required this.ok,
    required this.requirementsChecked,
    this.failingRequirements = const [],
    this.contractorId,
  });

  final DateTime asOf;
  final bool ok;
  final int requirementsChecked;
  final List<EligibilityRequirementAsOf> failingRequirements;
  final String? contractorId;

  factory CredentialValidityOnDateOut.fromJson(Map<String, dynamic> json) {
    final asOfRaw = json['as_of']?.toString() ?? '';
    final failing = json['failing_requirements'];
    return CredentialValidityOnDateOut(
      asOf:
          DateTime.tryParse(asOfRaw) ?? DateTime.parse('${asOfRaw}T00:00:00Z'),
      ok: json['ok'] == true,
      requirementsChecked: (json['requirements_checked'] as num?)?.toInt() ?? 0,
      failingRequirements:
          failing is List
              ? failing
                  .whereType<Map>()
                  .map(
                    (e) => EligibilityRequirementAsOf.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const [],
      contractorId: json['contractor_id']?.toString(),
    );
  }
}
