import 'dart:io';
import '../../core/config/app_config.dart';
import '../../domain/entities/balanca_entities.dart';

/// Repositório de leitura e escrita do arquivo ConfigBalanca.ini,
/// preservando 100% de compatibilidade com o formato legado do Delphi.
class IniConfigRepository {
  final String filePath;

  IniConfigRepository({this.filePath = 'ConfigBalanca.ini'});

  AppConfig load() {
    final file = File(filePath);
    if (!file.existsSync()) {
      return AppConfig.defaults();
    }

    final sections = <String, Map<String, String>>{};
    var currentSection = '';

    for (final rawLine in file.readAsLinesSync()) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith(';') || line.startsWith('#')) {
        continue;
      }
      if (line.startsWith('[') && line.endsWith(']')) {
        currentSection = line.substring(1, line.length - 1).toUpperCase();
        sections.putIfAbsent(currentSection, () => {});
      } else {
        final eqIdx = line.indexOf('=');
        if (eqIdx > 0 && currentSection.isNotEmpty) {
          final key = line.substring(0, eqIdx).trim();
          final value = line.substring(eqIdx + 1).trim();
          sections[currentSection]![key] = value;
        }
      }
    }

    String getStr(String sec, String key, String def) =>
        sections[sec]?[key] ?? def;
    int getInt(String sec, String key, int def) =>
        int.tryParse(getStr(sec, key, '')) ?? def;
    bool getBool(String sec, String key, bool def) =>
        getStr(sec, key, def ? 'S' : 'N').toUpperCase() == 'S';

    final banco = BancoConfig(
      host: getStr('BANCO', 'Host', 'localhost'),
      porta: getInt('BANCO', 'Porta', 3050),
      caminho: getStr('BANCO', 'Caminho', r'C:\GoUpSistemas\Dados\DADOS.FDB'),
      usuario: getStr('BANCO', 'Usuario', 'SYSDBA'),
      senha: getStr('BANCO', 'Senha', 'masterkey'),
    );

    final sistema = SistemaConfig(
      intervaloSegundos: getInt('SISTEMA', 'IntervaloSegundos', 15),
      modoFila: getBool('SISTEMA', 'ModoFila', true),
      minimizarBandeja: getBool('SISTEMA', 'MinimizarBandeja', true),
      iniciarComWindows: getBool('SISTEMA', 'IniciarComWindows', true),
    );

    final notificacoes = NotificacoesConfig(
      telegramAtivo: getBool('NOTIFICACOES', 'TelegramAtivo', false),
      telegramToken: getStr('NOTIFICACOES', 'TelegramToken', ''),
      telegramChatId: getStr('NOTIFICACOES', 'TelegramChatID', ''),
    );

    final apiRest = ApiRestConfig(
      ativa: getBool('API_REST', 'Ativa', true),
      porta: getInt('API_REST', 'Porta', 8085),
    );

    final agendamento = AgendamentoConfig(
      ativo: getBool('AGENDAMENTO', 'Ativo', true),
      horario: getStr('AGENDAMENTO', 'Horario', '23:00'),
    );

    final total = getInt('BALANCAS', 'Total', 0);
    final balancas = <ConfigBalanca>[];
    for (var i = 1; i <= total; i++) {
      final sec = 'BALANCA_$i';
      if (!sections.containsKey(sec)) continue;
      balancas.add(
        ConfigBalanca(
          id: getInt(sec, 'ID', i),
          nome: getStr(sec, 'Nome', 'Balança $i'),
          fabricante:
              FabricanteBalanca.fromString(getStr(sec, 'Fabricante', 'Toledo')),
          modelo: ModeloBalanca.fromString(getStr(sec, 'Modelo', 'Toledo Prix 5')),
          ip: getStr(sec, 'IP', '192.168.1.201'),
          porta: getInt(sec, 'Porta', 6500),
          setor: getInt(sec, 'Setor', 0),
          ativo: getBool(sec, 'Ativo', true),
          caminhoDLL: getStr(sec, 'CaminhoDLL', ''),
        ),
      );
    }

    return AppConfig(
      banco: banco,
      sistema: sistema,
      notificacoes: notificacoes,
      apiRest: apiRest,
      agendamento: agendamento,
      balancas: balancas,
    );
  }

  void save(AppConfig config) {
    final buf = StringBuffer();
    buf.writeln('[BANCO]');
    buf.writeln('Host=${config.banco.host}');
    buf.writeln('Porta=${config.banco.porta}');
    buf.writeln('Caminho=${config.banco.caminho}');
    buf.writeln('Usuario=${config.banco.usuario}');
    buf.writeln('Senha=${config.banco.senha}');
    buf.writeln();
    buf.writeln('[SISTEMA]');
    buf.writeln('IntervaloSegundos=${config.sistema.intervaloSegundos}');
    buf.writeln('ModoFila=${config.sistema.modoFila ? 'S' : 'N'}');
    buf.writeln('MinimizarBandeja=${config.sistema.minimizarBandeja ? 'S' : 'N'}');
    buf.writeln('IniciarComWindows=${config.sistema.iniciarComWindows ? 'S' : 'N'}');
    buf.writeln();
    buf.writeln('[NOTIFICACOES]');
    buf.writeln('TelegramAtivo=${config.notificacoes.telegramAtivo ? 'S' : 'N'}');
    buf.writeln('TelegramToken=${config.notificacoes.telegramToken}');
    buf.writeln('TelegramChatID=${config.notificacoes.telegramChatId}');
    buf.writeln();
    buf.writeln('[API_REST]');
    buf.writeln('Ativa=${config.apiRest.ativa ? 'S' : 'N'}');
    buf.writeln('Porta=${config.apiRest.porta}');
    buf.writeln();
    buf.writeln('[AGENDAMENTO]');
    buf.writeln('Ativo=${config.agendamento.ativo ? 'S' : 'N'}');
    buf.writeln('Horario=${config.agendamento.horario}');
    buf.writeln();
    buf.writeln('[BALANCAS]');
    buf.writeln('Total=${config.balancas.length}');
    buf.writeln();

    for (var i = 0; i < config.balancas.length; i++) {
      final b = config.balancas[i];
      b.id = i + 1;
      buf.writeln('[BALANCA_${b.id}]');
      buf.writeln('ID=${b.id}');
      buf.writeln('Nome=${b.nome}');
      buf.writeln('Fabricante=${b.fabricante.label}');
      buf.writeln('Modelo=${b.modelo.label}');
      buf.writeln('IP=${b.ip}');
      buf.writeln('Porta=${b.porta}');
      buf.writeln('Setor=${b.setor}');
      buf.writeln('Ativo=${b.ativo ? 'S' : 'N'}');
      buf.writeln('CaminhoDLL=${b.caminhoDLL}');
      buf.writeln();
    }

    File(filePath).writeAsStringSync(buf.toString());
  }
}
