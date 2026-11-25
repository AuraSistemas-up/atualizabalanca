import 'package:flutter/material.dart';
import 'core/logging/app_logger.dart';
import 'infrastructure/config/ini_config_repository.dart';
import 'infrastructure/database/firebird_isql_repository.dart';
import 'infrastructure/database/firebird_repository.dart';
import 'infrastructure/services/rest_server.dart';
import 'infrastructure/services/sync_service.dart';
import 'presentation/pages/dashboard_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final configRepo = IniConfigRepository(filePath: 'ConfigBalanca.ini');
  final config = configRepo.load();
  final logger = AppLogger(logDirectory: 'Logs');
  final dbRepo = FirebirdIsqlRepository();
  final syncService = SyncService(
    config: config,
    repository: dbRepo,
    logger: logger,
  );

  if (config.apiRest.ativa) {
    final restServer = RestServer(
      porta: config.apiRest.porta,
      logger: logger,
      onSincronizar: (total) => syncService.sincronizarAgora(cargaTotal: total),
      onObterStatus: () => config.balancas,
    );
    await restServer.iniciar();
  }

  runApp(
    AtualizaBalancaApp(
      config: config,
      configRepo: configRepo,
      dbRepo: dbRepo,
      syncService: syncService,
      logger: logger,
    ),
  );
}

class AtualizaBalancaApp extends StatelessWidget {
  final dynamic config;
  final IniConfigRepository configRepo;
  final BalancaDatabaseRepository dbRepo;
  final SyncService syncService;
  final AppLogger logger;

  const AtualizaBalancaApp({
    super.key,
    required this.config,
    required this.configRepo,
    required this.dbRepo,
    required this.syncService,
    required this.logger,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoUp Sistemas - AtualizaBalança',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
      home: DashboardPage(
        config: config,
        configRepo: configRepo,
        dbRepo: dbRepo,
        syncService: syncService,
        logger: logger,
      ),
    );
  }
}
