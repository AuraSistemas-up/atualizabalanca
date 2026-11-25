import '../../core/config/app_config.dart';
import '../../domain/entities/balanca_entities.dart';

/// Repositório de consulta ao banco Firebird em modo Não-Intrusivo (Read-Only),
/// preservando exatamente as queries SQL e regras de setor do sistema Delphi.
abstract class BalancaDatabaseRepository {
  Future<bool> testarConexao(BancoConfig config);
  Future<List<ProdutoPLU>> obterTodosProdutosBalanca(
    BancoConfig config, {
    int setor = 0,
  });
  Future<List<ProdutoPLU>> obterProdutosAlterados(
    BancoConfig config, {
    required DateTime dataCorte,
    int setor = 0,
  });
}

class FirebirdSqlQueries {
  FirebirdSqlQueries._();

  static const String selectProdutosBase = '''
SELECT
  P.PRD_ID,
  P.PRD_BALANCA_CODIGO,
  P.PRD_CODIGO,
  P.PRD_DESCRICAO,
  P.PRD_DESCRICAO_CURTA,
  P.PRD_PRECO_VENDA,
  P.PRD_BALANCA_VALIDADE,
  P.PRD_BALANCA_TIPO,
  P.PRD_BALANCA_TECLA,
  CASE
    WHEN (P.PRD_SETOR IS NOT NULL AND P.PRD_SETOR > 0) THEN P.PRD_SETOR
    WHEN (P.PRD_SUBGRUPO IS NOT NULL AND P.PRD_SUBGRUPO > 0) THEN P.PRD_SUBGRUPO
    WHEN (P.PRD_GRUPO IS NOT NULL AND P.PRD_GRUPO > 0) THEN (P.PRD_GRUPO + 10)
    ELSE 1
  END AS COD_SETOR,
  COALESCE(S.SET_DESCRICAO, SG.PSGR_DESCRICAO, G.PGRU_DESCRICAO, 'Geral') AS NOME_SETOR,
  P.PRD_STATUS,
  P.PRD_ULTIMA_ALTERACAO,
  P.PRD_INFADPROD,
  P.PRD_OBS_RESUMIDA,
  N.PRDN_PRODUTO,
  N.PRDN_PORCAO_QTDE,
  N.PRDN_VALOR_ENERGETICO,
  N.PRDN_CARBOIDRATO,
  N.PRDN_ACUCAR_TOTAL,
  N.PRDN_ACUCAR_ADICIONADO,
  N.PRDN_PROTEINA,
  N.PRDN_GORDURA_TOTAL,
  N.PRDN_GORDURA_SATURADA,
  N.PRDN_GORDURA_TRANS,
  N.PRDN_FIBRA,
  N.PRDN_SODIO
FROM TB_PRODUTO P
LEFT JOIN TB_SETOR S ON (S.SET_ID = P.PRD_SETOR)
LEFT JOIN TB_PROD_SUB_GRUPO SG ON (SG.PSGR_ID = P.PRD_SUBGRUPO)
LEFT JOIN TB_PROD_GRUPO G ON (G.PGRU_ID = P.PRD_GRUPO)
LEFT JOIN TB_PRODUTO_NUTRICIONAL N ON (N.PRDN_PRODUTO = P.PRD_ID)
WHERE P.PRD_BALANCA_CODIGO IS NOT NULL
  AND P.PRD_BALANCA_CODIGO > 0
''';
}

/// Implementação padrão em memória/mock para ambientes sem driver Firebird nativo,
/// permitindo testes e execução local imediata.
class InMemoryBalancaRepository implements BalancaDatabaseRepository {
  final List<ProdutoPLU> _produtos;

  InMemoryBalancaRepository([List<ProdutoPLU>? iniciais])
      : _produtos = iniciais ?? [];

  @override
  Future<bool> testarConexao(BancoConfig config) async {
    return config.caminho.isNotEmpty;
  }

  @override
  Future<List<ProdutoPLU>> obterTodosProdutosBalanca(
    BancoConfig config, {
    int setor = 0,
  }) async {
    return _produtos
        .where((p) => setor == 0 || p.setor == setor)
        .toList()
      ..sort((a, b) => a.codigoPLU.compareTo(b.codigoPLU));
  }

  @override
  Future<List<ProdutoPLU>> obterProdutosAlterados(
    BancoConfig config, {
    required DateTime dataCorte,
    int setor = 0,
  }) async {
    return _produtos
        .where((p) =>
            (setor == 0 || p.setor == setor) &&
            (p.ultimaAlteracao == null || !p.ultimaAlteracao!.isBefore(dataCorte)))
        .toList()
      ..sort((a, b) => a.codigoPLU.compareTo(b.codigoPLU));
  }
}
