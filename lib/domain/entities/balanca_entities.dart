enum FabricanteBalanca {
  balmak('Balmak'),
  filizola('Filizola'),
  toledo('Toledo'),
  urano('Urano'),
  elgin('Elgin'),
  ramuza('Ramuza'),
  systel('Systel');

  final String label;
  const FabricanteBalanca(this.label);

  static FabricanteBalanca fromString(String value) {
    final v = value.trim().toLowerCase();
    for (final f in FabricanteBalanca.values) {
      if (f.label.toLowerCase() == v) return f;
    }
    return FabricanteBalanca.toledo;
  }
}

enum ModeloBalanca {
  balmakAthena('Balmak Athena'),
  balmakAthenaLight('Balmak Athena Light'),
  balmakOrion('Balmak Orion'),
  balmakOrionTouch('Balmak Orion Touch'),
  filizolaPlatina('Filizola Platina'),
  filizolaPlatinaPlus('Filizola Platina Plus'),
  filizolaCS('Filizola CS'),
  toledoPrix4('Toledo Prix 4'),
  toledoPrix4Uno('Toledo Prix 4 Uno'),
  toledoPrix5('Toledo Prix 5'),
  toledoPrix5Plus('Toledo Prix 5 Plus'),
  toledoPrix6('Toledo Prix 6'),
  toledoPrix6Touch('Toledo Prix 6 Touch'),
  uranoTop('Urano Top'),
  uranoTopMax('Urano TopMax'),
  uranoIntegra('Urano Integra'),
  elginWind('Elgin Wind'),
  elginDP30('Elgin DP30'),
  ramuzaDCRCL('Ramuza DCR-CL'),
  systelCuora('Systel Cuora');

  final String label;
  const ModeloBalanca(this.label);

  static ModeloBalanca fromString(String value) {
    final v = value.trim().toLowerCase();
    for (final m in ModeloBalanca.values) {
      if (m.label.toLowerCase() == v || m.label.toLowerCase().contains(v)) {
        return m;
      }
    }
    return ModeloBalanca.toledoPrix5;
  }
}

enum TipoVendaPLU { peso, unidade }

enum StatusOperacao { pendente, sincronizado, erro }

class InfoNutricional {
  int porcaoQtde;
  String porcaoUnidade;
  int valorEnergetico;
  double carboidratos;
  double acucaresTotais;
  double acucaresAdicionados;
  double proteinas;
  double gordurasTotais;
  double gordurasSaturadas;
  double gordurasTrans;
  double fibraAlimentar;
  double sodio;

  InfoNutricional({
    this.porcaoQtde = 0,
    this.porcaoUnidade = 'g',
    this.valorEnergetico = 0,
    this.carboidratos = 0,
    this.acucaresTotais = 0,
    this.acucaresAdicionados = 0,
    this.proteinas = 0,
    this.gordurasTotais = 0,
    this.gordurasSaturadas = 0,
    this.gordurasTrans = 0,
    this.fibraAlimentar = 0,
    this.sodio = 0,
  });

  bool get possuiDados =>
      valorEnergetico > 0 || carboidratos > 0 || proteinas > 0;
}

class ProdutoPLU {
  final int id;
  final int codigoPLU;
  final String codigoBarras;
  final String descricao;
  final String descricaoCurta;
  final double precoVenda;
  final int validadeDias;
  final TipoVendaPLU tipoVenda;
  final int teclaAcesso;
  final int setor;
  final String nomeSetor;
  final bool ativo;
  final DateTime? ultimaAlteracao;
  final String receita;
  final String alergenicos;
  final String conservacao;
  final InfoNutricional nutricional;

  ProdutoPLU({
    this.id = 0,
    required this.codigoPLU,
    this.codigoBarras = '',
    required this.descricao,
    String? descricaoCurta,
    required this.precoVenda,
    this.validadeDias = 0,
    this.tipoVenda = TipoVendaPLU.peso,
    this.teclaAcesso = 0,
    this.setor = 1,
    this.nomeSetor = 'Geral',
    this.ativo = true,
    this.ultimaAlteracao,
    this.receita = '',
    this.alergenicos = '',
    this.conservacao = '',
    InfoNutricional? nutricional,
  })  : descricaoCurta = (descricaoCurta != null && descricaoCurta.trim().isNotEmpty)
            ? descricaoCurta.trim()
            : (descricao.trim().length > 25
                ? descricao.trim().substring(0, 25)
                : descricao.trim()),
        nutricional = nutricional ?? InfoNutricional();
}

class ConfigBalanca {
  int id;
  String nome;
  FabricanteBalanca fabricante;
  ModeloBalanca modelo;
  String ip;
  int porta;
  int setor;
  bool ativo;
  String caminhoDLL;
  bool online;
  DateTime? ultimaSincronizacao;
  String ultimoLog;
  int falhasConsecutivas;

  ConfigBalanca({
    required this.id,
    required this.nome,
    required this.fabricante,
    required this.modelo,
    required this.ip,
    required this.porta,
    this.setor = 0,
    this.ativo = true,
    this.caminhoDLL = '',
    this.online = false,
    this.ultimaSincronizacao,
    this.ultimoLog = '',
    this.falhasConsecutivas = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'fabricante': fabricante.label,
        'modelo': modelo.label,
        'ip': ip,
        'porta': porta,
        'setor': setor,
        'ativo': ativo,
        'online': online,
        'ultimaSincronizacao': ultimaSincronizacao?.toIso8601String(),
        'ultimoLog': ultimoLog,
      };
}

class Departamento {
  final int id;
  final int codigo;
  final String nome;
  final bool ativo;

  Departamento({
    required this.id,
    required this.codigo,
    required this.nome,
    this.ativo = true,
  });
}

class ResultadoEnvio {
  final bool sucesso;
  final int quantidadeItens;
  final DateTime dataHora;
  final int tempoMs;
  final String mensagem;

  ResultadoEnvio({
    required this.sucesso,
    required this.quantidadeItens,
    required this.dataHora,
    required this.tempoMs,
    required this.mensagem,
  });
}
