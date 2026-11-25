import 'dart:convert';
import 'dart:io';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';

typedef SyncCallback = Future<String> Function(bool cargaTotal);
typedef StatusCallback = List<ConfigBalanca> Function();

/// Micro-API REST embutida para integração com o ERP (porta padrão 8085).
class RestServer {
  final int porta;
  final AppLogger logger;
  final SyncCallback onSincronizar;
  final StatusCallback onObterStatus;

  HttpServer? _server;

  RestServer({
    this.porta = 8085,
    required this.logger,
    required this.onSincronizar,
    required this.onObterStatus,
  });

  bool get isRunning => _server != null;

  Future<bool> iniciar() async {
    try {
      await parar();
      _server = await HttpServer.bind(InternetAddress.anyIPv4, porta);
      _server!.listen(_handleRequest);
      logger.info('API REST iniciada na porta $porta.');
      return true;
    } catch (e) {
      logger.error('Falha ao iniciar API REST na porta $porta: $e');
      return false;
    }
  }

  Future<void> parar() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    request.response.headers.contentType = ContentType.json;
    try {
      final path = request.uri.path.toLowerCase();
      if (path == '/status') {
        final status = onObterStatus().map((b) => b.toJson()).toList();
        request.response.write(jsonEncode({'balancas': status}));
      } else if (path == '/logs') {
        final logs = logger.entries.take(50).map((e) => e.toJson()).toList();
        request.response.write(jsonEncode({'logs': logs}));
      } else if (path == '/sincronizar') {
        final total = request.uri.queryParameters['total'] == '1' ||
            request.uri.queryParameters['total'] == 'true';
        final msg = await onSincronizar(total);
        request.response.write(jsonEncode({'ok': true, 'mensagem': msg}));
      } else {
        request.response.statusCode = HttpStatus.notFound;
        request.response.write(jsonEncode({'erro': 'Endpoint não encontrado'}));
      }
    } catch (e) {
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.write(jsonEncode({'erro': e.toString()}));
    } finally {
      await request.response.close();
    }
  }
}
