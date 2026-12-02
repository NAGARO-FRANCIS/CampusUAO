import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_services.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'features/reminders/reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  await initNotifications();

  runApp(
    ProviderScope(
      // Riverpod 3 réessaie automatiquement un provider en erreur. Nos écrans
      // proposent eux-mêmes « Réessayer » : on désactive ce réessai automatique.
      retry: (retryCount, error) => null,
      child: const CampusApp(),
    ),
  );
}

class CampusApp extends ConsumerWidget {
  const CampusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appServicesProvider);
    return MaterialApp.router(
      title: 'CampusUAO',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark, // suit le réglage clair/sombre du téléphone
      routerConfig: ref.watch(routerProvider),
    );
  }
}
