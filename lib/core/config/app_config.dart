import '../../domain/entities/balanca_entities.dart';

class BancoConfig {
  String host;
  int porta;
  String caminho;
  String usuario;
  String senha;

  BancoConfig({
    this.host = 'localhost',
    this.porta = 3050,
    this.caminho = r'C:\GoUpSistemas\Dados\DADOS.FDB',
    this.usuario = 'SYSDBA',
    this.senha = 'masterkey',
  });
}

class SistemaConfig {
  int intervaloSegundos;
  bool modoFila;
  bool minimizarBandeja;
  bool iniciarComWindows;

  SistemaConfig({
    this.intervaloSegundos = 15,
    this.modoFila = true,
    this.minimizarBandeja = true,
    this.iniciarComWindows = true,
  });
}

class NotificacoesConfig {
  bool telegramAtivo;
  String telegramToken;
  String telegramChatId;

  NotificacoesConfig({
    this.telegramAtivo = false,
    this.telegramToken = '',
    this.telegramChatId = '',
  });
}

class ApiRestConfig {
  bool ativa;
  int porta;

  ApiRestConfig({
    this.ativa = true,
    this.porta = 8085,
  });
}

class AgendamentoConfig {
  bool ativo;
  String horario;

  AgendamentoConfig({
    this.ativo = true,
    this.horario = '23:00',
  });
}

class AppConfig {
  final BancoConfig banco;
  final SistemaConfig sistema;
  final NotificacoesConfig notificacoes;
  final ApiRestConfig apiRest;
  final AgendamentoConfig agendamento;
  final List<ConfigBalanca> balancas;

  AppConfig({
    required this.banco,
    required this.sistema,
    required this.notificacoes,
    required this.apiRest,
    required this.agendamento,
    required this.balancas,
  });

  factory AppConfig.defaults() => AppConfig(
        banco: BancoConfig(),
        sistema: SistemaConfig(),
        notificacoes: NotificacoesConfig(),
        apiRest: ApiRestConfig(),
        agendamento: AgendamentoConfig(),
        balancas: [],
      );
}
