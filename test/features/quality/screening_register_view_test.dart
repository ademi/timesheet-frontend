import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/app/data/repositories/auth_repository.dart';
import 'package:rostiq/core/auth/jwt_claims.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/core/services/token_storage.dart';
import 'package:rostiq/features/contractor_onboarding/data/onboarding_progress_store.dart';
import 'package:rostiq/features/credentials/data/repositories/credentials_repository.dart';
import 'package:rostiq/features/quality/controllers/screening_register_controller.dart';
import 'package:rostiq/features/quality/data/models/screening_register_models.dart';
import 'package:rostiq/features/quality/views/screening_register_view.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCredentialsRepository extends Mock
    implements CredentialsRepository {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  JwtClaims? claims;

  @override
  JwtClaims? get jwtClaims => claims;

  @override
  String? get accessToken => claims == null ? null : 'token';
}

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockCredentialsRepository repository;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_screening_register_',
    );
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return storageDirectory.path;
      }
      return null;
    });
    await GetStorage.init();
  });

  tearDownAll(() async {
    try {
      await storageDirectory.delete(recursive: true);
    } on PathAccessException {
      // Windows may keep GetStorage handles open until process exit.
    }
  });

  setUp(() {
    Get.reset();
    Get.testMode = true;
    tokenStorage = _FakeTokenStorage();
    tokenStorage.claims = const JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: ['credentials.read'],
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    session = SessionService(
      tokenStorage: tokenStorage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
    repository = _MockCredentialsRepository();
    when(
      () => repository.getScreeningRegister(
        asOf: any(named: 'asOf'),
        includeEnded: any(named: 'includeEnded'),
      ),
    ).thenAnswer(
      (_) async => [
        ScreeningRegisterRowOut(
          credentialId: 'cred-1',
          contractorId: 'c-1',
          contractorName: 'Sam Worker',
          credentialType: 'ndis_worker_screening',
          clearanceStatus: 'cleared',
          clearanceOutcome: 'cleared',
          roleName: 'Support Worker',
          isRiskAssessed: true,
          nwsdLinkStatus: 'linked',
          provenanceState: 'tenant_copy',
        ),
      ],
    );
    when(
      () => repository.exportScreeningRegisterCsv(
        asOf: any(named: 'asOf'),
        includeEnded: any(named: 'includeEnded'),
      ),
    ).thenAnswer((_) async => Uint8List.fromList('a,b\n'.codeUnits));

    Get.put(
      ScreeningRegisterController(
        repository: repository,
        session: session,
      ),
    );
  });

  tearDown(Get.reset);

  testWidgets('renders s 18 rows and CSV action', (tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(home: ScreeningRegisterView()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Worker Screening Register (s 18)'), findsOneWidget);
    expect(find.text('Sam Worker'), findsOneWidget);
    expect(find.textContaining('Risk-assessed'), findsWidgets);
    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('Include departed workers'), findsOneWidget);
  });
}
