import 'package:flutter/material.dart';
import 'core/logging/app_logger.dart';
import 'infrastructure/config/ini_config_repository.dart';
import 'infrastructure/database/firebird_isql_repository.dart';
import 'infrastructure/database/firebird_repository.dart';
import 'infrastructure/services/rest_server.dart';
import 'infrastructure/services/sync_service.dart';
import 'presentation/pages/dashboard_page.dart';
import 'presentation/theme/app_theme.dart';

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
    AuraCargaApp(
      config: config,
      configRepo: configRepo,
      dbRepo: dbRepo,
      syncService: syncService,
      logger: logger,
    ),
  );
}

class AuraCargaApp extends StatelessWidget {
  final dynamic config;
  final IniConfigRepository configRepo;
  final BalancaDatabaseRepository dbRepo;
  final SyncService syncService;
  final AppLogger logger;

  const AuraCargaApp({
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
      title: 'Aura Carga • GoUp Sistemas',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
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
