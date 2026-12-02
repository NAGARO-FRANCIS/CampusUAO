import 'package:campus_uao/core/db/app_database.dart';
import 'package:campus_uao/core/network/providers.dart';
import 'package:campus_uao/main.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/fake_adapter.dart';

Map<String, dynamic> _announcementJson(
  String id,
  String category,
  String title, {
  String body = 'Contenu avec 7 h 30',
}) => {
  'id': id,
  'title': title,
  'body': body,
  'category': category,
  'authorName': 'Service scolarité',
  'publishedAt': '2026-11-18T08:00:00Z',
};

void main() {
  late ScriptedAdapter adapter;
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    adapter = ScriptedAdapter((o) {
      if (o.path == '/auth/login') {
        return jsonResponse({
          'accessToken': 'acc-1',
          'refreshToken': 'ref-1',
          'user': {
            'id': 'usr-1',
            'email': 'kassi.daniel@uao.edu.ci',
            'fullName': 'Daniel Kassi',
            'role': 'student',
            'group': 'M2-INFO',
          },
        });
      }
      if (o.path == '/announcements') {
        return jsonResponse({
          'items': [
            _announcementJson(
              'ann-001',
              'examens',
              'Calendrier des examens du premier semestre',
            ),
            _announcementJson(
              'ann-002',
              'bibliotheque',
              'Nouveaux horaires de la bibliothèque',
              body: 'Ouvert de 7 h 30 à 20 h.',
            ),
          ],
          'nextCursor': null,
        });
      }
      if (o.path == '/announcements/ann-002') {
        return jsonResponse(
          _announcementJson(
            'ann-002',
            'bibliotheque',
            'Nouveaux horaires de la bibliothèque',
            body: 'Ouvert de 7 h 30 à 20 h.',
          ),
        );
      }
      if (o.path == '/auth/logout') {
        return jsonResponse(null, 204);
      }
      return jsonResponse({});
    });
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'sans session, redirection vers la connexion ; connexion puis déconnexion',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            dioProvider.overrideWithValue(fakeDio(adapter)),
          ],
          child: const CampusApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Personne n'est connecté : l'écran de connexion s'affiche.
      expect(find.byKey(const Key('login-submit')), findsOneWidget);

      // 2. Connexion : le routeur envoie vers le tableau de bord.
      await tester.enterText(
        find.byKey(const Key('login-email')),
        'kassi.daniel@uao.edu.ci',
      );
      await tester.enterText(
        find.byKey(const Key('login-password')),
        'pass1234',
      );
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text('Votre campus, vos services, au même endroit.'),
        findsOneWidget,
      );

      // 3. Onglet Profil, puis déconnexion : retour à la connexion.
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Se déconnecter'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login-submit')), findsOneWidget);
    },
  );

  testWidgets('une annonce s’ouvre par son URL /annonces/:id', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          dioProvider.overrideWithValue(fakeDio(adapter)),
        ],
        child: const CampusApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-email')),
      'kassi.daniel@uao.edu.ci',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'pass1234');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Annonces').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nouveaux horaires de la bibliothèque'));
    await tester.pumpAndSettle();
    expect(find.textContaining('7 h 30'), findsOneWidget);
  });
}
