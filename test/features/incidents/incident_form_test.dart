import 'package:campus_uao/features/incidents/platform/device_services.dart';
import 'package:campus_uao/features/incidents/domain/incident.dart';
import 'package:campus_uao/features/incidents/presentation/incident_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeLocationService extends LocationService {
  FakeLocationService(this.result);
  final LocationResult result;

  @override
  Future<LocationResult> read() async => result;
  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

Future<void> pumpForm(WidgetTester tester, LocationResult location) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        locationServiceProvider.overrideWithValue(FakeLocationService(location)),
      ],
      child: const MaterialApp(home: IncidentFormPage()),
    ),
  );
  await tester.pump(); // laisse la lecture de position se terminer
}

void main() {
  testWidgets(
    "le bouton Envoyer est désactivé tant qu'aucune catégorie n'est choisie",
    (tester) async {
      await pumpForm(tester, const LocationOk(7.69, -5.03, 12));
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('incident-submit')),
      );
      expect(button.onPressed, isNull);
    },
  );

  testWidgets('une description trop courte affiche un message', (tester) async {
    await pumpForm(tester, const LocationOk(7.69, -5.03, 12));
    await tester.enterText(
      find.byKey(const Key('incident-description')),
      'court',
    );
    await tester.pump();
    expect(find.text('Au moins 10 caractères.'), findsOneWidget);
  });

  testWidgets('position obtenue : elle est affichée avec sa précision',
      (tester) async {
    await pumpForm(tester, const LocationOk(7.69, -5.03, 12));
    expect(find.textContaining('7.69000'), findsOneWidget);
    expect(find.text('Précision : ± 12 m'), findsOneWidget);
  });

  testWidgets(
    'localisation refusée définitivement : bouton vers les paramètres',
    (tester) async {
      await pumpForm(tester, const LocationDeniedForever());
      expect(find.text('Ouvrir les paramètres'), findsOneWidget);
    },
  );

  testWidgets("service de localisation coupé : bouton pour l'activer",
      (tester) async {
    await pumpForm(tester, const LocationServiceOff());
    expect(find.text('Activer'), findsOneWidget);
  });
}
