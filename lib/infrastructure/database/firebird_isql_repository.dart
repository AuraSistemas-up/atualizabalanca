import 'dart:io';
import '../../core/config/app_config.dart';
import '../../domain/entities/balanca_entities.dart';
import 'firebird_repository.dart';

/// Repositório Firebird real (Read-Only) via `isql.exe` do Firebird,
/// permitindo consulta direta ao DADOS.FDB sem necessidade de compilação nativa.
class FirebirdIsqlRepository implements BalancaDatabaseRepository {
  String? _findIsqlPath() {
    const candidates = [
      r'C:\Program Files\Firebird\Firebird_5_0\isql.exe',
      r'C:\Program Files\Firebird\Firebird_4_0\isql.exe',
      r'C:\Program Files\Firebird\Firebird_3_0\isql.exe',
      r'C:\Program Files\Firebird\Firebird_2_5\bin\isql.exe',
      r'C:\Program Files (x86)\Firebird\Firebird_2_5\bin\isql.exe',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) {
        return c;
      }
    }
    try {
      final res = Process.runSync('where', ['isql']);
      if (res.exitCode == 0) {
        final first = res.stdout.toString().trim().split(RegExp(r'\r?\n')).first.trim();
        if (first.isNotEmpty && File(first).existsSync()) return first;
      }
    } catch (_) {}
    return null;
  }

  Future<String> _runQuery(BancoConfig config, String sql) async {
    final isql = _findIsqlPath();
    if (isql == null) {
      throw Exception('Executável isql.exe do Firebird não encontrado.');
    }
    final dbConn = '${config.host}/${config.porta}:${config.caminho}';
    final tempFile = File('${Directory.systemTemp.path}${Platform.pathSeparator}ab_query.sql');
    await tempFile.writeAsString('SET HEADING OFF;\nSET LIST ON;\n$sql;\nEXIT;\n');
    try {
      final res = await Process.run(
        isql,
        ['-u', config.usuario, '-p', config.senha, '-ch', 'WIN1252', '-i', tempFile.path, dbConn],
      );
      if (res.exitCode != 0) {
        throw Exception('Erro Firebird (${res.exitCode}): ${res.stderr}');
      }
      return res.stdout.toString();
    } finally {
      if (tempFile.existsSync()) {
        tempFile.deleteSync();
      }
    }
  }

  @override
  Future<bool> testarConexao(BancoConfig config) async {
    try {
      await _runQuery(config, 'SELECT 1 FROM RDB\$DATABASE');
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<ProdutoPLU>> obterTodosProdutosBalanca(
    BancoConfig config, {
    int setor = 0,
  }) async {
    final sql = '''
${FirebirdSqlQueries.selectProdutosBase}
  AND ($setor = 0 OR
       P.PRD_SETOR = $setor OR
       P.PRD_SUBGRUPO = $setor OR
       P.PRD_GRUPO = $setor OR
       (P.PRD_GRUPO + 10) = $setor)
ORDER BY P.PRD_BALANCA_CODIGO ASC
''';
    final out = await _runQuery(config, sql);
    return _parseListOutput(out);
  }

  @override
  Future<List<ProdutoPLU>> obterProdutosAlterados(
    BancoConfig config, {
    required DateTime dataCorte,
    int setor = 0,
  }) async {
    final corteStr =
        '${dataCorte.year}-${dataCorte.month.toString().padLeft(2, '0')}-${dataCorte.day.toString().padLeft(2, '0')} '
        '${dataCorte.hour.toString().padLeft(2, '0')}:${dataCorte.minute.toString().padLeft(2, '0')}:${dataCorte.second.toString().padLeft(2, '0')}';
    final sql = '''
${FirebirdSqlQueries.selectProdutosBase}
  AND P.PRD_ULTIMA_ALTERACAO >= '$corteStr'
  AND ($setor = 0 OR
       P.PRD_SETOR = $setor OR
       P.PRD_SUBGRUPO = $setor OR
       P.PRD_GRUPO = $setor OR
       (P.PRD_GRUPO + 10) = $setor)
ORDER BY P.PRD_BALANCA_CODIGO ASC
''';
    final out = await _runQuery(config, sql);
    return _parseListOutput(out);
  }

  List<ProdutoPLU> _parseListOutput(String out) {
    final produtos = <ProdutoPLU>[];
    final current = <String, String>{};

    void flush() {
      if (current.isEmpty || !current.containsKey('PRD_BALANCA_CODIGO')) return;
      final plu = int.tryParse(current['PRD_BALANCA_CODIGO'] ?? '') ?? 0;
      if (plu <= 0) return;

      produtos.add(
        ProdutoPLU(
          id: int.tryParse(current['PRD_ID'] ?? '') ?? 0,
          codigoPLU: plu,
          codigoBarras: current['PRD_CODIGO'] ?? '',
          descricao: current['PRD_DESCRICAO'] ?? '',
          descricaoCurta: current['PRD_DESCRICAO_CURTA'],
          precoVenda: double.tryParse(current['PRD_PRECO_VENDA'] ?? '') ?? 0.0,
          validadeDias: int.tryParse(current['PRD_BALANCA_VALIDADE'] ?? '') ?? 0,
          tipoVenda: (int.tryParse(current['PRD_BALANCA_TIPO'] ?? '') ?? 0) == 1
              ? TipoVendaPLU.unidade
              : TipoVendaPLU.peso,
          teclaAcesso: int.tryParse(current['PRD_BALANCA_TECLA'] ?? '') ?? 0,
          setor: int.tryParse(current['COD_SETOR'] ?? '') ?? 1,
          nomeSetor: current['NOME_SETOR'] ?? 'Geral',
          ativo: (current['PRD_STATUS'] ?? 'A') == 'A',
          receita: current['PRD_INFADPROD'] ?? '',
          alergenicos: current['PRD_OBS_RESUMIDA'] ?? '',
          nutricional: InfoNutricional(
            porcaoQtde: int.tryParse(current['PRDN_PORCAO_QTDE'] ?? '') ?? 0,
            valorEnergetico: int.tryParse(current['PRDN_VALOR_ENERGETICO'] ?? '') ?? 0,
            carboidratos: double.tryParse(current['PRDN_CARBOIDRATO'] ?? '') ?? 0,
            acucaresTotais: double.tryParse(current['PRDN_ACUCAR_TOTAL'] ?? '') ?? 0,
            acucaresAdicionados: double.tryParse(current['PRDN_ACUCAR_ADICIONADO'] ?? '') ?? 0,
            proteinas: double.tryParse(current['PRDN_PROTEINA'] ?? '') ?? 0,
            gordurasTotais: double.tryParse(current['PRDN_GORDURA_TOTAL'] ?? '') ?? 0,
            gordurasSaturadas: double.tryParse(current['PRDN_GORDURA_SATURADA'] ?? '') ?? 0,
            gordurasTrans: double.tryParse(current['PRDN_GORDURA_TRANS'] ?? '') ?? 0,
            fibraAlimentar: double.tryParse(current['PRDN_FIBRA'] ?? '') ?? 0,
            sodio: double.tryParse(current['PRDN_SODIO'] ?? '') ?? 0,
          ),
        ),
      );
      current.clear();
    }

    for (final raw in out.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty) {
        flush();
        continue;
      }
      final idx = line.indexOf(' ');
      if (idx > 0) {
        final key = line.substring(0, idx).trim();
        final val = line.substring(idx + 1).trim();
        current[key] = val == '<null>' ? '' : val;
      }
    }
    flush();
    return produtos;
  }
}
