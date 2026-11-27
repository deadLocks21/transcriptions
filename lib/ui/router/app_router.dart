import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/application/session_state.dart';
import 'package:transcriptions/infrastructure/providers/session_providers.dart';
import 'package:transcriptions/infrastructure/providers/settings_providers.dart';
import 'package:transcriptions/ui/pages/auth/otp_verify.page.dart';
import 'package:transcriptions/ui/pages/auth/phone_entry.page.dart';
import 'package:transcriptions/ui/pages/call_detail/call_detail.page.dart';
import 'package:transcriptions/ui/pages/home/home.page.dart';
import 'package:transcriptions/ui/pages/settings/settings.page.dart';

part 'app_router.g.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const settings = '/settings';
  static const login = '/login';
  static const otp = '/login/code';
  static String call(String id) => '/calls/$id';
}

/// Router unique, piloté par [SessionState] : hors session, tout mène à la
/// connexion (numéro, puis code) ; connecté, la connexion mène à l'accueil.
@Riverpod(keepAlive: true)
GoRouter goRouter(Ref ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(apiSettingsControllerProvider, (_, _) => refresh.value++);
  ref.listen(sessionControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      return switch (ref.read(sessionControllerProvider)) {
        Anonymous() => loc == AppRoutes.login ? null : AppRoutes.login,
        OtpRequested() || SessionExpired() => loc == AppRoutes.otp ? null : AppRoutes.otp,
        Authenticated() => loc.startsWith(AppRoutes.login) ? AppRoutes.home : null,
      };
    },
    routes: [
      GoRoute(path: AppRoutes.home, builder: (_, _) => const HomePage()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const PhoneEntryPage()),
      GoRoute(path: AppRoutes.otp, builder: (_, _) => const OtpVerifyPage()),
      GoRoute(path: AppRoutes.settings, builder: (_, _) => const SettingsPage()),
      GoRoute(path: '/calls/:id', builder: (_, st) => CallDetailPage(callId: st.pathParameters['id']!)),
    ],
  );
}
