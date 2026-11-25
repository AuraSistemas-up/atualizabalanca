import 'dart:io';
import 'dart:typed_data';
import '../../core/formatting/positional_formatter.dart';
import '../../domain/entities/balanca_entities.dart';

abstract class BalancaProtocol {
  ConfigBalanca get balanca;
  String get nomeDriver;

  Future<bool> testarConectividade() async {
    try {
      final socket = await Socket.connect(
        balanca.ip,
        balanca.porta,
        timeout: const Duration(seconds: 3),
      );
      await socket.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<ResultadoEnvio> enviarProdutos(List<ProdutoPLU> produtos);
  Future<ResultadoEnvio> limparBalanca();
}

/// Utilitários compartilhados para framing e checksums de protocolos seriais/TCP.
class ProtocolCodec {
  ProtocolCodec._();

  static const int stx = 0x02;
  static const int etx = 0x03;

  static int checksumXor(List<int> data) {
    var bcc = 0;
    for (final b in data) {
      bcc ^= b;
    }
    return bcc & 0xFF;
  }

  static int checksumBccSum(List<int> data) {
    var sum = 0;
    for (final b in data) {
      sum += b;
    }
    return sum % 256;
  }

  /// Monta pacote: STX + payload(CP1252) + ETX + [checksum opcional]
  static Uint8List framePacket(
    String payload, {
    bool includeXor = false,
    bool includeBccSum = false,
  }) {
    final payloadBytes = PositionalFormatter.encodeWindows1252(payload);
    final hasChecksum = includeXor || includeBccSum;
    final result = Uint8List(payloadBytes.length + (hasChecksum ? 3 : 2));
    result[0] = stx;
    result.setRange(1, 1 + payloadBytes.length, payloadBytes);
    result[1 + payloadBytes.length] = etx;
    if (includeXor) {
      result[result.length - 1] = checksumXor(payloadBytes);
    } else if (includeBccSum) {
      result[result.length - 1] = checksumBccSum(payloadBytes);
    }
    return result;
  }
}
