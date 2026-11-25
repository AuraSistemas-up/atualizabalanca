import 'dart:io';
import 'dart:typed_data';
import '../../core/formatting/positional_formatter.dart';
import '../../domain/entities/balanca_entities.dart';
import 'balanca_protocol.dart';

/// Gerador de layouts Toledo (ITENSAUT.TXT, TXINFO.TXT, TXRECEIT.TXT)
/// com paridade byte-a-byte em relação ao UProtocoloToledo.pas.
class ToledoLayoutGenerator {
  ToledoLayoutGenerator._();

  static String formatarLinhaItemAut(ProdutoPLU p) {
    final setor = PositionalFormatter.padLeftZero(p.setor > 0 ? p.setor : 1, 2);
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final codigo = PositionalFormatter.padLeftZero(p.codigoPLU, 6);
    final preco = PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6);
    final validade = PositionalFormatter.padLeftZero(p.validadeDias, 3);
    final descricao = PositionalFormatter.padRightSpace(p.descricaoCurta, 25);
    return '$setor$tipo$codigo$preco$validade$descricao';
  }

  static List<String> gerarLinhasItensAut(List<ProdutoPLU> produtos) {
    return produtos.map(formatarLinhaItemAut).toList();
  }

  static Uint8List gerarBytesItensAut(List<ProdutoPLU> produtos) {
    return PositionalFormatter.encodeLinesWindows1252(gerarLinhasItensAut(produtos));
  }

  static String? formatarLinhaNutricional(ProdutoPLU p) {
    final n = p.nutricional;
    if (!n.possuiDados) return null;

    return PositionalFormatter.padLeftZero(p.codigoPLU, 6) +
        PositionalFormatter.padLeftZero(n.porcaoQtde, 3) +
        PositionalFormatter.padRightSpace(n.porcaoUnidade, 2) +
        PositionalFormatter.padLeftZero(n.valorEnergetico, 4) +
        PositionalFormatter.padLeftZero((n.carboidratos * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.acucaresTotais * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.acucaresAdicionados * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.proteinas * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.gordurasTotais * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.gordurasSaturadas * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.gordurasTrans * 10).round(), 4) +
        PositionalFormatter.padLeftZero((n.fibraAlimentar * 10).round(), 4) +
        PositionalFormatter.padLeftZero(n.sodio.round(), 4);
  }

  static List<String> gerarLinhasNutricional(List<ProdutoPLU> produtos) {
    final linhas = <String>[];
    for (final p in produtos) {
      final linha = formatarLinhaNutricional(p);
      if (linha != null) linhas.add(linha);
    }
    return linhas;
  }

  static Uint8List gerarBytesNutricional(List<ProdutoPLU> produtos) {
    return PositionalFormatter.encodeLinesWindows1252(gerarLinhasNutricional(produtos));
  }

  static String? formatarLinhaReceita(ProdutoPLU p) {
    var textoExtra = p.receita.trim();
    if (p.alergenicos.trim().isNotEmpty) {
      if (textoExtra.isNotEmpty) {
        textoExtra = '$textoExtra | ';
      }
      textoExtra = '${textoExtra}ALÉRGICOS: ${p.alergenicos.trim()}';
    }
    if (textoExtra.isEmpty) return null;

    final textoTruncado =
        textoExtra.length > 500 ? textoExtra.substring(0, 500) : textoExtra;
    return '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}$textoTruncado';
  }

  static List<String> gerarLinhasReceitas(List<ProdutoPLU> produtos) {
    final linhas = <String>[];
    for (final p in produtos) {
      final linha = formatarLinhaReceita(p);
      if (linha != null) linhas.add(linha);
    }
    return linhas;
  }

  static Uint8List gerarBytesReceitas(List<ProdutoPLU> produtos) {
    return PositionalFormatter.encodeLinesWindows1252(gerarLinhasReceitas(produtos));
  }
}

class ToledoProtocol extends BalancaProtocol {
  @override
  final ConfigBalanca balanca;

  ToledoProtocol(this.balanca);

  @override
  String get nomeDriver => 'Toledo Prix (${balanca.modelo.label})';

  @override
  Future<ResultadoEnvio> enviarProdutos(List<ProdutoPLU> produtos) async {
    final sw = Stopwatch()..start();
    if (produtos.isEmpty) {
      return ResultadoEnvio(
        sucesso: true,
        quantidadeItens: 0,
        dataHora: DateTime.now(),
        tempoMs: 0,
        mensagem: 'Nenhum produto a transmitir.',
      );
    }

    try {
      final socket = await Socket.connect(
        balanca.ip,
        balanca.porta,
        timeout: const Duration(seconds: 3),
      );
      var enviados = 0;
      try {
        for (final p in produtos) {
          final payload = PositionalFormatter.padLeftZero(p.setor, 2) +
              PositionalFormatter.padLeftZero(p.codigoPLU, 6) +
              PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6) +
              PositionalFormatter.padLeftZero(p.validadeDias, 3) +
              PositionalFormatter.padRightSpace(p.descricaoCurta, 25);
          socket.add(ProtocolCodec.framePacket(payload));
          enviados++;
          await Future.delayed(const Duration(milliseconds: 10));
        }
        await socket.flush();
      } finally {
        await socket.close();
      }
      sw.stop();
      return ResultadoEnvio(
        sucesso: true,
        quantidadeItens: enviados,
        dataHora: DateTime.now(),
        tempoMs: sw.elapsedMilliseconds,
        mensagem:
            '$enviados produtos transmitidos diretamente via socket para Toledo Prix (${balanca.ip}).',
      );
    } catch (_) {
      // Fallback: pasta de monitoramento Toledo (ITENSAUT.TXT, TXINFO.TXT, TXRECEIT.TXT)
      final pasta = balanca.caminhoDLL.trim();
      if (pasta.isNotEmpty && Directory(pasta).existsSync()) {
        final sep = Platform.pathSeparator;
        File('$pasta${sep}ITENSAUT.TXT')
            .writeAsBytesSync(ToledoLayoutGenerator.gerarBytesItensAut(produtos));

        final nutBytes = ToledoLayoutGenerator.gerarBytesNutricional(produtos);
        if (nutBytes.isNotEmpty) {
          File('$pasta${sep}TXINFO.TXT').writeAsBytesSync(nutBytes);
        }

        final recBytes = ToledoLayoutGenerator.gerarBytesReceitas(produtos);
        if (recBytes.isNotEmpty) {
          File('$pasta${sep}TXRECEIT.TXT').writeAsBytesSync(recBytes);
        }

        sw.stop();
        return ResultadoEnvio(
          sucesso: true,
          quantidadeItens: produtos.length,
          dataHora: DateTime.now(),
          tempoMs: sw.elapsedMilliseconds,
          mensagem:
              '${produtos.length} produtos e tabelas nutricionais gerados para carga Toledo em $pasta.',
        );
      }

      sw.stop();
      return ResultadoEnvio(
        sucesso: false,
        quantidadeItens: 0,
        dataHora: DateTime.now(),
        tempoMs: sw.elapsedMilliseconds,
        mensagem:
            'Não foi possível conectar na Toledo Prix (${balanca.ip}:${balanca.porta}). Verifique o IP ou configure a pasta de carga.',
      );
    }
  }

  @override
  Future<ResultadoEnvio> limparBalanca() async {
    final sw = Stopwatch()..start();
    try {
      final socket = await Socket.connect(
        balanca.ip,
        balanca.porta,
        timeout: const Duration(seconds: 3),
      );
      try {
        socket.add(ProtocolCodec.framePacket('CCL'));
        await socket.flush();
      } finally {
        await socket.close();
      }
      sw.stop();
      return ResultadoEnvio(
        sucesso: true,
        quantidadeItens: 0,
        dataHora: DateTime.now(),
        tempoMs: sw.elapsedMilliseconds,
        mensagem: 'Comando de limpeza enviado para Toledo Prix (${balanca.ip}).',
      );
    } catch (e) {
      sw.stop();
      return ResultadoEnvio(
        sucesso: false,
        quantidadeItens: 0,
        dataHora: DateTime.now(),
        tempoMs: sw.elapsedMilliseconds,
        mensagem:
            'Não foi possível conectar na Toledo Prix (${balanca.ip}:${balanca.porta}) para zerar a memória.',
      );
    }
  }
}
