import 'package:go_router/go_router.dart';

import '../../features/integrations/xero/bindings/xero_binding.dart';
import '../../features/integrations/xero/views/xero_settings_view.dart';
import '../../features/payroll/bindings/payroll_binding.dart';
import '../../features/quality/bindings/quality_bindings.dart';
import '../../features/quality/controllers/key_personnel_controller.dart';
import '../../features/quality/views/audit_config_view.dart';
import '../../features/quality/views/key_personnel_view.dart';
import '../../features/payroll/views/staff_add_view.dart';
import '../../features/payroll/views/staff_detail_view.dart';
import '../constants/app_permissions.dart';
import '../routes/app_routes.dart';
import '../routes/middlewares/auth_route_utils.dart';
import 'go_router_params.dart';

/// Full-screen staff management GoRoutes (Add Staff, detail, etc.).
List<RouteBase> buildStaffGoRoutes() => [
  GoRoute(
    path: AppRoutes.staffAdd,
    redirect: (context, state) {
      final denied = redirectMissingPermission(
        route: state.matchedLocation,
        anyOf: const [AppPermissions.tenantMembersManage],
      );
      return denied?.name;
    },
    builder: (context, state) {
      syncGetxFromGoRouterState(state);
      StaffAddBinding().dependencies();
      return const StaffAddView();
    },
  ),
  GoRoute(
    path: AppRoutes.staffDetail,
    redirect: (context, state) {
      final denied = redirectMissingPermission(
        route: state.matchedLocation,
        anyOf: const [AppPermissions.tenantMembersManage],
      );
      return denied?.name;
    },
    builder: (context, state) {
      syncGetxFromGoRouterState(state);
      StaffDetailBinding().dependencies();
      return const StaffDetailView();
    },
  ),
  GoRoute(
    path: AppRoutes.staffXeroSettings,
    redirect: (context, state) {
      final denied = redirectMissingPermission(
        route: state.matchedLocation,
        anyOf: const [AppPermissions.integrationsXeroManage],
      );
      return denied?.name;
    },
    builder: (context, state) {
      syncGetxFromGoRouterState(state);
      XeroSettingsBinding().dependencies();
      return const XeroSettingsView();
    },
  ),
  GoRoute(
    path: AppRoutes.staffAuditConfig,
    redirect: (context, state) {
      final denied = redirectMissingPermission(
        route: state.matchedLocation,
        anyOf: AppPermissions.auditConfigReadAnyOf,
      );
      return denied?.name;
    },
    builder: (context, state) {
      syncGetxFromGoRouterState(state);
      AuditConfigBinding().dependencies();
      return const AuditConfigView();
    },
  ),
  GoRoute(
    path: AppRoutes.staffKeyPersonnel,
    redirect: (context, state) {
      final denied = redirectMissingPermission(
        route: state.matchedLocation,
        anyOf: KeyPersonnelController.readAnyOf,
      );
      return denied?.name;
    },
    builder: (context, state) {
      syncGetxFromGoRouterState(state);
      KeyPersonnelBinding().dependencies();
      return const KeyPersonnelView();
    },
  ),
  // BE default OAuth return → staff path (preserve ?xero=… for FE-1).
  GoRoute(
    path: AppRoutes.xeroSettingsOAuthReturn,
    redirect: (context, state) {
      final q = state.uri.query;
      return q.isEmpty
          ? AppRoutes.staffXeroSettings
          : '${AppRoutes.staffXeroSettings}?$q';
    },
  ),
];
