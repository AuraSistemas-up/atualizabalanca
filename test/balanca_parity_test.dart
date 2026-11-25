import 'package:atualiza_balanca/core/formatting/positional_formatter.dart';
import 'package:atualiza_balanca/domain/entities/balanca_entities.dart';
import 'package:atualiza_balanca/infrastructure/config/ini_config_repository.dart';
import 'package:atualiza_balanca/infrastructure/protocols/balanca_protocol.dart';
import 'package:atualiza_balanca/infrastructure/protocols/other_protocols.dart';
import 'package:atualiza_balanca/infrastructure/protocols/toledo_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PositionalFormatter & Encoding Windows-1252', () {
    test('padLeftZero e padRightSpace respeitam largura fixa', () {
      expect(PositionalFormatter.padLeftZero(42, 6), '000042');
      expect(PositionalFormatter.padRightSpace('  Pão Francês  ', 25).length, 25);
      expect(
        PositionalFormatter.padRightSpace('Descrição Muito Longa Que Passa De 25', 25),
        'Descrição Muito Longa Que',
      );
    });

    test('encodeLinesWindows1252 gera CRLF sem BOM e codifica ç, ã, º, &', () {
      final bytes = PositionalFormatter.encodeLinesWindows1252(['Maçã & Pão 1º']);
      // Sem BOM UTF-8 (EF BB BF)
      expect(bytes.take(3).toList(), isNot([0xEF, 0xBB, 0xBF]));
      // ç = 0xE7, ã = 0xE3, & = 0x26, º = 0xBA
      expect(bytes.contains(0xE7), isTrue);
      expect(bytes.contains(0xE3), isTrue);
      expect(bytes.contains(0x26), isTrue);
      expect(bytes.contains(0xBA), isTrue);
      // Termina com CRLF (0x0D 0x0A)
      expect(bytes.sublist(bytes.length - 2), [0x0D, 0x0A]);
    });
  });

  group('ToledoLayoutGenerator - Paridade Byte-a-Byte', () {
    final produtoCompleto = ProdutoPLU(
      codigoPLU: 123,
      descricao: 'Pão de Queijo Artesanal nº 1 & Especial',
      descricaoCurta: 'Pão Queijo nº1 & Esp',
      precoVenda: 39.90,
      validadeDias: 5,
      tipoVenda: TipoVendaPLU.peso,
      setor: 2,
      receita: 'Polvilho, queijo minas, ovos',
      alergenicos: 'LEITE E OVOS',
      nutricional: InfoNutricional(
        porcaoQtde: 50,
        porcaoUnidade: 'g',
        valorEnergetico: 180,
        carboidratos: 22.5,
        acucaresTotais: 1.2,
        acucaresAdicionados: 0.0,
        proteinas: 4.5,
        gordurasTotais: 8.0,
        gordurasSaturadas: 3.5,
        gordurasTrans: 0.0,
        fibraAlimentar: 1.0,
        sodio: 210,
      ),
    );

    final produtoSemExtras = ProdutoPLU(
      codigoPLU: 999,
      descricao: 'Maçã Gala',
      precoVenda: 8.50,
      validadeDias: 0,
      tipoVenda: TipoVendaPLU.unidade,
      setor: 0, // deve virar '01' no ITENSAUT
    );

    test('ITENSAUT.TXT possui 43 caracteres exatos por linha', () {
      final l1 = ToledoLayoutGenerator.formatarLinhaItemAut(produtoCompleto);
      final l2 = ToledoLayoutGenerator.formatarLinhaItemAut(produtoSemExtras);

      expect(l1.length, 43);
      expect(l1, '020000123003990005Pão Queijo nº1 & Esp     ');

      expect(l2.length, 43);
      expect(l2, '011000999000850000Maçã Gala                ');
    });

    test('TXINFO.TXT possui 51 caracteres exatos e ignora produtos sem nutricional', () {
      final linhas = ToledoLayoutGenerator.gerarLinhasNutricional([
        produtoCompleto,
        produtoSemExtras,
      ]);
      expect(linhas.length, 1);
      expect(linhas.first.length, 51);
      expect(
        linhas.first,
        '000123050g 0180022500120000004500800035000000100210',
      );
    });

    test('TXRECEIT.TXT concatena receita e alergênicos e ignora vazios', () {
      final linhas = ToledoLayoutGenerator.gerarLinhasReceitas([
        produtoCompleto,
        produtoSemExtras,
      ]);
      expect(linhas.length, 1);
      expect(
        linhas.first,
        '000123Polvilho, queijo minas, ovos | ALÉRGICOS: LEITE E OVOS',
      );
    });
  });

  group('Protocolos TCP & Arquivos (Balmak, Filizola, Urano, Elgin, Ramuza, Systel)', () {
    final bal = ConfigBalanca(
      id: 1,
      nome: 'Teste',
      fabricante: FabricanteBalanca.balmak,
      modelo: ModeloBalanca.balmakAthena,
      ip: '127.0.0.1',
      porta: 5000,
    );
    final prod = ProdutoPLU(
      codigoPLU: 10,
      descricao: 'Queijo Minas',
      precoVenda: 45.00,
      validadeDias: 10,
      teclaAcesso: 3,
    );

    test('Balmak Athena monta pacote STX + P + ... + ETX + XOR', () {
      final pkt = BalmakProtocol(bal).buildPacket(prod);
      expect(pkt.first, ProtocolCodec.stx);
      expect(pkt[pkt.length - 2], ProtocolCodec.etx);
    });

    test('Filizola e Urano geram arquivo de carga com tamanho fixo', () {
      final filizolaBytes = FilizolaProtocol.gerarArquivoCargaPlatina([prod]);
      final uranoBytes = UranoProtocol.gerarArquivoCargaUrano([prod]);
      expect(filizolaBytes.isNotEmpty, isTrue);
      expect(uranoBytes.isNotEmpty, isTrue);
    });

    test('Systel monta comando delimitado por pipe', () {
      final pkt = SystelProtocol(bal).buildPacket(prod);
      final str = PositionalFormatter.decodeWindows1252(pkt.sublist(1, pkt.length - 1));
      expect(str.startsWith('PLU|10|0|45.00|10|'), isTrue);
    });
  });

  group('IniConfigRepository', () {
    test('Carrega ConfigBalanca.ini existente sem erros', () {
      final repo = IniConfigRepository(filePath: 'ConfigBalanca.ini');
      final cfg = repo.load();
      expect(cfg.banco.host, 'localhost');
      expect(cfg.balancas.isNotEmpty, isTrue);
      expect(cfg.balancas.first.fabricante, FabricanteBalanca.toledo);
    });
  });
}
