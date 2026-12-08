import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/app/constants/app_permissions.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/features/quality/controllers/audit_config_controller.dart';
import 'package:rostiq/features/quality/data/models/quality_config_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';

class _MockQualityRepository extends Mock implements QualityRepository {}

class _MockSession extends Mock implements SessionService {}

Map<String, dynamic> _configJson({
  Map<String, dynamic> overrides = const {},
  List<String> overridden = const [],
}) => {
  'tenant_id': 't1',
  'effective': {
    'p1_incident_hours': 24,
    'p2_incident_business_days': 5,
    'cap_default_due_days': 30,
    'risk_role_update_business_days': 10,
    'retention_years': 7,
    'credential_alert_lead_days': [60, 30, 14],
    'note_late_grace_minutes': 60,
    'sa_roster_gate_mode': 'warn',
    'module_2a_enabled': false,
    'audit_external_share': false,
    ...overrides,
  },
  'platform_defaults': {
    'p1_incident_hours': 24,
    'p2_incident_business_days': 5,
    'cap_default_due_days': 30,
    'credential_alert_lead_days': [60, 30, 14],
    'note_late_grace_minutes': 60,
    'sa_roster_gate_mode': 'warn',
    'module_2a_enabled': false,
    'audit_external_share': false,
  },
  'tenant_overrides': overrides,
  'overridden_fields': overridden,
  'updated_at': '2026-12-05T10:00:00Z',
  'disclaimer': 'Configuration aid only.',
};

void main() {
  group('QualityConfigOut.fromJson', () {
    test('parses effective values, overrides and disclaimer', () {
      final cfg = QualityConfigOut.fromJson(
        _configJson(
          overrides: {'cap_default_due_days': 45},
          overridden: ['cap_default_due_days'],
        ),
      );
      expect(cfg.effective.capDefaultDueDays, 45);
      expect(cfg.effective.credentialAlertLeadDays, [60, 30, 14]);
      expect(cfg.isOverridden('cap_default_due_days'), isTrue);
      expect(cfg.isOverridden('p1_incident_hours'), isFalse);
      expect(cfg.disclaimer, 'Configuration aid only.');
    });

    test('is defensive about missing and string-typed fields', () {
      final cfg = QualityConfigOut.fromJson({
        'effective': {'p1_incident_hours': '12'},
      });
      expect(cfg.effective.p1IncidentHours, 12);
      expect(cfg.effective.saRosterGateMode, isNull);
      expect(cfg.disclaimer, '');
    });
  });

  group('AuditConfigController patch body', () {
    late _MockQualityRepository repo;
    late _MockSession session;
    late AuditConfigController c;

    setUp(() {
      repo = _MockQualityRepository();
      session = _MockSession();
      when(
        () => session.hasPermission(AppPermissions.tenantsManage),
      ).thenReturn(true);
      when(() => session.hasAny(any())).thenReturn(true);
      c = AuditConfigController(repository: repo, session: session);
    });

    tearDown(() => c.onClose());

    test('sends only changed overrides and null to clear', () async {
      when(() => repo.getQualityConfig()).thenAnswer(
        (_) async => QualityConfigOut.fromJson(
          _configJson(
            overrides: {'cap_default_due_days': 45},
            overridden: ['cap_default_due_days'],
          ),
        ),
      );
      await c.loadConfig();

      // Clear existing CAP override, override P1 hours.
      c.setOverride('cap_default_due_days', false);
      c.setOverride('p1_incident_hours', true);
      c.p1HoursCtrl.text = '12';

      final body = c.buildPatchBody();
      expect(body, isNotNull);
      expect(body!['p1_incident_hours'], 12);
      expect(body.containsKey('cap_default_due_days'), isTrue);
      expect(body['cap_default_due_days'], isNull);
      expect(body.containsKey('note_late_grace_minutes'), isFalse);
    });

    test('rejects invalid credential bands and non-numeric values', () async {
      when(() => repo.getQualityConfig()).thenAnswer(
        (_) async => QualityConfigOut.fromJson(_configJson()),
      );
      await c.loadConfig();

      c.setOverride('credential_alert_lead_days', true);
      c.credentialBandsCtrl.text = '30, abc';
      c.setOverride('note_late_grace_minutes', true);
      c.noteGraceCtrl.text = '-5';

      expect(c.buildPatchBody(), isNull);
      expect(c.fieldErrors['credential_alert_lead_days'], isNotNull);
      expect(c.fieldErrors['note_late_grace_minutes'], isNotNull);
    });

    test('parses credential bands sorted descending and deduped', () async {
      when(() => repo.getQualityConfig()).thenAnswer(
        (_) async => QualityConfigOut.fromJson(_configJson()),
      );
      await c.loadConfig();

      c.setOverride('credential_alert_lead_days', true);
      c.credentialBandsCtrl.text = '7, 30, 60, 30';
      final body = c.buildPatchBody();
      expect(body!['credential_alert_lead_days'], [60, 30, 7]);
    });

    test('can enable audit_external_share override', () async {
      when(() => repo.getQualityConfig()).thenAnswer(
        (_) async => QualityConfigOut.fromJson(_configJson()),
      );
      await c.loadConfig();

      c.setOverride(QualityConfigKeys.auditExternalShare, true);
      c.auditExternalShare.value = true;
      final body = c.buildPatchBody();
      expect(body![QualityConfigKeys.auditExternalShare], isTrue);
    });
  });
}
