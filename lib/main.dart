import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:go_router/go_router.dart';

import 'app/bindings/initial_binding.dart';
import 'app/router/app_go_router.dart';
import 'app/routes/app_pages.dart';
import 'app/services/push_notification_service.dart';
import 'app/themes/app_colors.dart';
import 'core/auth/web_visibility.dart';
import 'core/services/session_service.dart';
import 'core/services/token_refresh_service.dart';
import 'core/services/token_storage.dart';
import 'core/time/tenant_civil_time.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ensureTimezoneDatabaseInitialized();
  // Firebase must be ready before any FCM background isolate runs. Register
  // the handler before runApp; skip quietly when this platform has no config.
  if (!kIsWeb) {
    final firebaseReady = await ensureFirebaseInitialized();
    if (firebaseReady) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    }
  }
  // Web-only: use clean path URLs (no `#`) so browser history, refresh, and the
  // back/forward buttons reconcile with routing predictably.
  if (kIsWeb) {
    setUrlStrategy(PathUrlStrategy());
    // AppNavigator uses GoRouter.push/replace for detail screens. By default
    // go_router does **not** mirror imperative navigations into the browser
    // address bar, so `?id=` / `?step=` never appear and refresh cannot
    // restore the screen. Reflect the top route (including query) in the URL.
    GoRouter.optionURLReflectsImperativeAPIs = true;
  }
  await GetStorage.init();
  final tokenStorage = TokenStorage();
  await tokenStorage.loadFromStorage();

  Get.put<TokenStorage>(tokenStorage, permanent: true);

  // Bind go_router before InitialBinding so GatewayController session resume
  // can navigate via AppNavigator on web.
  final GoRouter? webRouter = kIsWeb ? createAppGoRouter() : null;
  InitialBinding().dependencies();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(RostiqApp(webRouter: webRouter));
}

class RostiqApp extends StatefulWidget {
  const RostiqApp({super.key, this.webRouter});

  /// Non-null on web; owns browser history via go_router.
  final GoRouter? webRouter;

  @override
  State<RostiqApp> createState() => _RostiqAppState();
}

class _RostiqAppState extends State<RostiqApp> with WidgetsBindingObserver {
  void Function()? _unsubscribeWebVisibility;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (kIsWeb) {
      _unsubscribeWebVisibility = subscribeWebVisibilityResume(
        _refreshSessionIfNeeded,
      );
    }
  }

  @override
  void dispose() {
    _unsubscribeWebVisibility?.call();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshSessionIfNeeded();
    }
  }

  Future<void> _refreshSessionIfNeeded() async {
    if (!Get.isRegistered<TokenStorage>()) return;
    final tokenStorage = Get.find<TokenStorage>();
    final nearExpiry = tokenStorage.needsProactiveRefresh();
    final expired = tokenStorage.needsSessionRefresh;
    if (!nearExpiry && !expired) {
      return;
    }
    if (!Get.isRegistered<TokenRefreshService>()) return;

    try {
      final outcome = await Get.find<TokenRefreshService>().refreshIfNeeded(
        // Near-expiry still has a valid access JWT; force rotates early.
        force: nearExpiry,
      );
      if (outcome == TokenRefreshOutcome.success &&
          Get.isRegistered<SessionService>()) {
        await Get.find<SessionService>().hydrateFromMeContext();
      }
    } catch (_) {
      // Next API call will use AuthInterceptor refresh-or-logout flow.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      ensureScreenSize: true,
      // `.sp` scales fonts by the window size relative to the 390x844 phone
      // design. On web the window is far larger than a phone, so the raw scale
      // grows well above 1 — never enlarge beyond the design size on tablet/web.
      fontSizeResolver: (fontSize, instance) {
        final scale = instance.scaleText;
        return fontSize * (scale > 1 ? 1 : scale);
      },
      builder: (context, child) {
        final theme = _appTheme();
        final router = widget.webRouter;
        if (router != null) {
          // GetMaterialApp.router keeps GetX snackbars/DI while go_router owns
          // browser history and deep links on web.
          return GetMaterialApp.router(
            title: 'Rostiq',
            debugShowCheckedModeBanner: false,
            theme: theme,
            routerDelegate: router.routerDelegate,
            routeInformationParser: router.routeInformationParser,
            routeInformationProvider: router.routeInformationProvider,
            backButtonDispatcher: router.backButtonDispatcher,
          );
        }
        return GetMaterialApp(
          title: 'Rostiq',
          debugShowCheckedModeBanner: false,
          theme: theme,
          initialBinding: InitialBinding(),
          initialRoute: AppPages.initial,
          getPages: AppPages.routes,
        );
      },
    );
  }
}

@visibleForTesting
ThemeData appTheme() => _appTheme();

ThemeData _appTheme() {
  return ThemeData(
    fontFamily: 'Roboto',
    colorScheme: const ColorScheme.light(
      primary: AppColors.brand,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.brandSoft,
      secondary: AppColors.cta,
      onSecondary: AppColors.onCta,
      surface: AppColors.surface,
      onSurface: AppColors.textDark,
      error: AppColors.error,
    ),
    scaffoldBackgroundColor: AppColors.background,
    cardTheme: CardThemeData(
      color: AppColors.cardBackground,
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: AppColors.divider, width: 1),
      ),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: AppColors.brand,
      foregroundColor: AppColors.textLight,
      iconTheme: const IconThemeData(color: AppColors.textLight),
      actionsIconTheme: const IconThemeData(color: AppColors.textLight),
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 17.sp,
        fontWeight: FontWeight.w700,
        color: AppColors.textLight,
      ),
    ),
    // AppBar bottoms use brand green; M3 defaults label to primary (same green).
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.textLight,
      unselectedLabelColor: Color(0xB3FFFFFF),
      indicatorColor: AppColors.textLight,
      dividerColor: Colors.transparent,
    ),
    // B+: coral CTAs; teal stays on ColorScheme.primary for focus/selection.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.cta,
        foregroundColor: AppColors.onCta,
        textStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.cta,
      foregroundColor: AppColors.onCta,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        textStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.onCta;
        }
        return null;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.cta;
        }
        return null;
      }),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.cta;
        }
        return null;
      }),
      checkColor: const WidgetStatePropertyAll(AppColors.onCta),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.cardBackground,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: AppColors.divider, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 14.r, vertical: 12.r),
    ),
    textTheme: TextTheme(
      bodyLarge: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 16.sp,
        color: AppColors.textDark,
      ),
    ),
    useMaterial3: true,
  );
}
