import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/home/presentation/home_page.dart';
import '../features/announcements/presentation/announcement_detail_page.dart';
import '../features/announcements/presentation/announcements_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/auth/presentation/session.dart';
import '../features/auth/presentation/splash_page.dart';
import '../features/bookings/presentation/my_bookings_page.dart';
import '../features/bookings/presentation/rooms_page.dart';
import '../features/bookings/presentation/slots_page.dart';
import '../features/incidents/presentation/incident_form_page.dart';
import '../features/incidents/presentation/incidents_page.dart';
import '../features/profile/presentation/profile_page.dart';
import 'home_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (previous, next) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/demarrage',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final location = state.matchedLocation;
      if (session.isLoading && !session.hasValue) {
        return location == '/demarrage' ? null : '/demarrage';
      }

      final user = session.value;
      final isPublic = location == '/connexion' || location == '/inscription';
      if (user == null) return isPublic ? null : '/connexion';
      if (isPublic || location == '/demarrage') return '/accueil';
      if (location.startsWith('/admin') && !user.isAdmin) return '/annonces';
      return null;
    },
    routes: [
      GoRoute(
        path: '/demarrage',
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: '/connexion',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/inscription',
        builder: (context, state) => const RegisterPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/accueil',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/annonces',
                builder: (context, state) => const AnnouncementsPage(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) =>
                        AnnouncementDetailPage(id: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/salles',
                builder: (context, state) => const RoomsPage(),
                routes: [
                  GoRoute(
                    path: 'mes-reservations',
                    builder: (context, state) => const MyBookingsPage(),
                  ),
                  GoRoute(
                    path: ':roomId',
                    builder: (context, state) => SlotsPage(
                      roomId: state.pathParameters['roomId']!,
                      initialDate: state.uri.queryParameters['date'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/signalements',
                builder: (context, state) => const IncidentsPage(),
                routes: [
                  GoRoute(
                    path: 'nouveau',
                    builder: (context, state) => const IncidentFormPage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profil',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
