import 'dart:io';
import 'dart:typed_data';
import '../../core/formatting/positional_formatter.dart';
import '../../domain/entities/balanca_entities.dart';
import 'balanca_protocol.dart';
import 'toledo_protocol.dart';

class ProtocolFactory {
  ProtocolFactory._();

  static BalancaProtocol create(ConfigBalanca balanca) {
    switch (balanca.fabricante) {
      case FabricanteBalanca.toledo:
        return ToledoProtocol(balanca);
      case FabricanteBalanca.balmak:
        return BalmakProtocol(balanca);
      case FabricanteBalanca.filizola:
        return FilizolaProtocol(balanca);
      case FabricanteBalanca.urano:
        return UranoProtocol(balanca);
      case FabricanteBalanca.elgin:
        return ElginProtocol(balanca);
      case FabricanteBalanca.ramuza:
        return RamuzaProtocol(balanca);
      case FabricanteBalanca.systel:
        return SystelProtocol(balanca);
    }
  }
}

/// Base para protocolos TCP que enviam 1 pacote por produto.
abstract class _TcpPacketProtocol extends BalancaProtocol {
  @override
  final ConfigBalanca balanca;

  _TcpPacketProtocol(this.balanca);

  Uint8List buildPacket(ProdutoPLU p);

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
          socket.add(buildPacket(p));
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
        mensagem: '$enviados produtos transmitidos para $nomeDriver (${balanca.ip}).',
      );
    } catch (e) {
      sw.stop();
      return ResultadoEnvio(
        sucesso: false,
        quantidadeItens: 0,
        dataHora: DateTime.now(),
        tempoMs: sw.elapsedMilliseconds,
        mensagem: 'Erro na transmissão $nomeDriver (${balanca.ip}:${balanca.porta}): $e',
      );
    }
  }

  @override
  Future<ResultadoEnvio> limparBalanca() async {
    return ResultadoEnvio(
      sucesso: false,
      quantidadeItens: 0,
      dataHora: DateTime.now(),
      tempoMs: 0,
      mensagem: 'Limpeza de memória não suportada via TCP para $nomeDriver.',
    );
  }
}

class BalmakProtocol extends _TcpPacketProtocol {
  BalmakProtocol(super.balanca);

  @override
  String get nomeDriver => 'Balmak (${balanca.modelo.label})';

  @override
  Uint8List buildPacket(ProdutoPLU p) {
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final payload = 'P'
        '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}'
        '$tipo'
        '${PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6)}'
        '${PositionalFormatter.padLeftZero(p.validadeDias, 3)}'
        '${PositionalFormatter.padRightSpace(p.descricaoCurta, 25)}'
        '${PositionalFormatter.padLeftZero(p.teclaAcesso, 3)}';
    return ProtocolCodec.framePacket(payload, includeXor: true);
  }
}

class FilizolaProtocol extends _TcpPacketProtocol {
  FilizolaProtocol(super.balanca);

  @override
  String get nomeDriver => 'Filizola (${balanca.modelo.label})';

  @override
  Uint8List buildPacket(ProdutoPLU p) {
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final payload = 'C'
        '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}'
        '$tipo'
        '${PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6)}'
        '${PositionalFormatter.padLeftZero(p.validadeDias, 3)}'
        '${PositionalFormatter.padRightSpace(p.descricaoCurta, 20)}';
    return ProtocolCodec.framePacket(payload, includeBccSum: true);
  }

  static Uint8List gerarArquivoCargaPlatina(List<ProdutoPLU> produtos) {
    final lines = produtos.map((p) {
      final tipo = p.tipoVenda == TipoVendaPLU.peso ? 'P' : 'U';
      return PositionalFormatter.padLeftZero(p.codigoPLU, 6) +
          tipo +
          PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6) +
          PositionalFormatter.padLeftZero(p.validadeDias, 3) +
          PositionalFormatter.padRightSpace(p.descricaoCurta, 20);
    }).toList();
    return PositionalFormatter.encodeLinesWindows1252(lines);
  }
}

class UranoProtocol extends _TcpPacketProtocol {
  UranoProtocol(super.balanca);

  @override
  String get nomeDriver => 'Urano (${balanca.modelo.label})';

  @override
  Uint8List buildPacket(ProdutoPLU p) {
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final payload = '1'
        '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}'
        '$tipo'
        '${PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6)}'
        '${PositionalFormatter.padLeftZero(p.validadeDias, 3)}'
        '${PositionalFormatter.padRightSpace(p.descricaoCurta, 20)}';
    return ProtocolCodec.framePacket(payload, includeBccSum: true);
  }

  static Uint8List gerarArquivoCargaUrano(List<ProdutoPLU> produtos) {
    final lines = produtos.map((p) {
      final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
      return '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}*$tipo'
          '${PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6)}'
          '${PositionalFormatter.padLeftZero(p.validadeDias, 3)}'
          '${PositionalFormatter.padRightSpace(p.descricaoCurta, 20)}';
    }).toList();
    return PositionalFormatter.encodeLinesWindows1252(lines);
  }
}

class ElginProtocol extends _TcpPacketProtocol {
  ElginProtocol(super.balanca);

  @override
  String get nomeDriver => 'Elgin (${balanca.modelo.label})';

  @override
  Uint8List buildPacket(ProdutoPLU p) {
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final payload = 'P'
        '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}'
        '$tipo'
        '${PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6)}'
        '${PositionalFormatter.padLeftZero(p.validadeDias, 3)}'
        '${PositionalFormatter.padRightSpace(p.descricaoCurta, 25)}';
    return ProtocolCodec.framePacket(payload, includeXor: true);
  }
}

class RamuzaProtocol extends _TcpPacketProtocol {
  RamuzaProtocol(super.balanca);

  @override
  String get nomeDriver => 'Ramuza (${balanca.modelo.label})';

  @override
  Uint8List buildPacket(ProdutoPLU p) {
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final payload = 'P'
        '${PositionalFormatter.padLeftZero(p.codigoPLU, 6)}'
        '$tipo'
        '${PositionalFormatter.padLeftZero((p.precoVenda * 100).round(), 6)}'
        '${PositionalFormatter.padLeftZero(p.validadeDias, 3)}'
        '${PositionalFormatter.padRightSpace(p.descricaoCurta, 25)}';
    return ProtocolCodec.framePacket(payload, includeXor: true);
  }
}

class SystelProtocol extends _TcpPacketProtocol {
  SystelProtocol(super.balanca);

  @override
  String get nomeDriver => 'Systel (${balanca.modelo.label})';

  @override
  Uint8List buildPacket(ProdutoPLU p) {
    final tipo = p.tipoVenda == TipoVendaPLU.peso ? '0' : '1';
    final preco = p.precoVenda.toStringAsFixed(2);
    final payload =
        'PLU|${p.codigoPLU}|$tipo|$preco|${p.validadeDias}|${PositionalFormatter.padRightSpace(p.descricaoCurta, 24)}';
    return ProtocolCodec.framePacket(payload);
  }
}
