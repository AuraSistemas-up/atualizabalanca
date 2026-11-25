import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../database/firebird_repository.dart';
import '../protocols/other_protocols.dart';

/// Serviço de monitoramento periódico, agendamento de carga total e disparo manual.
class SyncService {
  AppConfig config;
  final BalancaDatabaseRepository repository;
  final AppLogger logger;

  Timer? _timer;
  bool _executando = false;
  DateTime? _ultimaDataCargaTotal;

  SyncService({
    required this.config,
    required this.repository,
    required this.logger,
  });

  bool get isRunning => _timer != null;

  void iniciar() {
    parar();
    final seg = config.sistema.intervaloSegundos > 0
        ? config.sistema.intervaloSegundos
        : 15;
    _timer = Timer.periodic(Duration(seconds: seg), (_) => _ciclo());
    logger.info('Monitoramento automático iniciado (intervalo: ${seg}s).');
  }

  void parar() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _ciclo() async {
    if (_executando) return;
    _executando = true;
    try {
      if (_deveExecutarCargaTotalAgendada()) {
        logger.info('Executando carga total agendada (${config.agendamento.horario}).');
        await sincronizarAgora(cargaTotal: true);
        _ultimaDataCargaTotal = DateTime.now();
      } else {
        await sincronizarAgora(cargaTotal: false);
      }
    } finally {
      _executando = false;
    }
  }

  bool _deveExecutarCargaTotalAgendada() {
    if (!config.agendamento.ativo) return false;
    final agora = DateTime.now();
    final hhmm =
        '${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';
    if (hhmm != config.agendamento.horario) return false;
    if (_ultimaDataCargaTotal == null) return true;
    return _ultimaDataCargaTotal!.year != agora.year ||
        _ultimaDataCargaTotal!.month != agora.month ||
        _ultimaDataCargaTotal!.day != agora.day;
  }

  Future<String> sincronizarAgora({required bool cargaTotal}) async {
    final balancasAtivas = config.balancas.where((b) => b.ativo).toList();
    if (balancasAtivas.isEmpty) {
      logger.warn('Nenhuma balança ativa configurada.');
      return 'Nenhuma balança ativa configurada.';
    }

    final corte = DateTime.now().subtract(
      Duration(seconds: config.sistema.intervaloSegundos),
    );

    var totalSucesso = 0;
    for (final bal in balancasAtivas) {
      final produtos = cargaTotal
          ? await repository.obterTodosProdutosBalanca(
              config.banco,
              setor: bal.setor,
            )
          : await repository.obterProdutosAlterados(
              config.banco,
              dataCorte: corte,
              setor: bal.setor,
            );

      final driver = ProtocolFactory.create(bal);
      final res = await driver.enviarProdutos(produtos);

      bal.online = res.sucesso;
      bal.ultimaSincronizacao = res.dataHora;
      bal.ultimoLog = res.mensagem;
      if (res.sucesso) {
        bal.falhasConsecutivas = 0;
        totalSucesso++;
        logger.success('[${bal.nome}] ${res.mensagem}');
      } else {
        bal.falhasConsecutivas++;
        logger.error('[${bal.nome}] ${res.mensagem}');
        if (bal.falhasConsecutivas == 3) {
          await _enviarTelegram(
            '⚠️ [${bal.nome}] 3 falhas consecutivas: ${res.mensagem}',
          );
        }
      }
    }

    return 'Sincronização concluída: $totalSucesso/${balancasAtivas.length} balanças atualizadas.';
  }

  Future<void> _enviarTelegram(String mensagem) async {
    final n = config.notificacoes;
    if (!n.telegramAtivo || n.telegramToken.isEmpty || n.telegramChatId.isEmpty) {
      return;
    }
    try {
      final client = HttpClient();
      final uri = Uri.parse(
        'https://api.telegram.org/bot${n.telegramToken}/sendMessage',
      );
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'chat_id': n.telegramChatId, 'text': mensagem}));
      await req.close();
      client.close();
    } catch (_) {
      // Ignora erro de rede no Telegram
    }
  }
}
