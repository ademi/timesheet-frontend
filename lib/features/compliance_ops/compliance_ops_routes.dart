import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../app/routes/middlewares/actor_guard.dart';
import '../../app/routes/middlewares/auth_guard.dart';
import '../shell/contractor_shell.dart';
import 'bindings/compliance_ops_binding.dart';
import 'views/contractor_profile_ops_view.dart';

/// Compliance ops GetPages that are not part of the Quality hub.
///
/// Staff Quality & Compliance routes live in [QualityPages].
abstract final class ComplianceOpsPages {
  ComplianceOpsPages._();

  static List<GetPage> get routes => [
    GetPage(
      name: AppRoutes.contractorProfile,
      middlewares: [AuthGuard(), ActorGuard()],
      binding: ContractorProfileOpsBinding(),
      page: () => contractorShellPage(const ContractorProfileOpsView()),
      transition: Transition.fadeIn,
    ),
  ];
}
