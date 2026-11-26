import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';
import '../../infrastructure/database/firebird_repository.dart';
import '../../infrastructure/protocols/other_protocols.dart';
import '../../infrastructure/protocols/toledo_protocol.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';

class ProdutosPage extends StatefulWidget {
  final AppConfig config;
  final BalancaDatabaseRepository dbRepo;
  final AppLogger logger;

  const ProdutosPage({
    super.key,
    required this.config,
    required this.dbRepo,
    required this.logger,
  });

  @override
  State<ProdutosPage> createState() => _ProdutosPageState();
}

class _ProdutosPageState extends State<ProdutosPage> {
  final _pastaCtrl = TextEditingController(text: 'CargaExportada');
  final _buscaCtrl = TextEditingController();
  FabricanteBalanca _fabricante = FabricanteBalanca.toledo;
  List<ProdutoPLU> _produtos = [];
  bool _carregando = false;

  @override
  void initState() {
    super.initState();
    _carregarProdutos();
  }

  Future<void> _carregarProdutos() async {
    setState(() => _carregando = true);
    try {
      final lista =
          await widget.dbRepo.obterTodosProdutosBalanca(widget.config.banco);
      if (mounted) setState(() => _produtos = lista);
    } catch (e) {
      widget.logger.error('Erro ao consultar Firebird: $e');
      if (mounted) setState(() => _produtos = []);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _exportarArquivos() {
    if (_produtos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhum produto para exportar.')),
      );
      return;
    }

    final pasta = _pastaCtrl.text.trim();
    final dir = Directory(pasta);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final sep = Platform.pathSeparator;

    if (_fabricante == FabricanteBalanca.toledo) {
      File('$pasta${sep}ITENSAUT.TXT')
          .writeAsBytesSync(ToledoLayoutGenerator.gerarBytesItensAut(_produtos));
      final nut = ToledoLayoutGenerator.gerarBytesNutricional(_produtos);
      if (nut.isNotEmpty) File('$pasta${sep}TXINFO.TXT').writeAsBytesSync(nut);
      final rec = ToledoLayoutGenerator.gerarBytesReceitas(_produtos);
      if (rec.isNotEmpty) File('$pasta${sep}TXRECEIT.TXT').writeAsBytesSync(rec);
    } else if (_fabricante == FabricanteBalanca.filizola) {
      File('$pasta${sep}CADTXT.TXT')
          .writeAsBytesSync(FilizolaProtocol.gerarArquivoCargaPlatina(_produtos));
    } else if (_fabricante == FabricanteBalanca.urano) {
      File('$pasta${sep}URANO.TXT')
          .writeAsBytesSync(UranoProtocol.gerarArquivoCargaUrano(_produtos));
    }

    widget.logger.success(
      'Exportação ${_fabricante.label} concluída em "$pasta" (${_produtos.length} itens).',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Arquivos gerados em "$pasta"!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final termo = _buscaCtrl.text.trim().toLowerCase();
    final filtrados = termo.isEmpty
        ? _produtos
        : _produtos
            .where((p) =>
                p.codigoPLU.toString().contains(termo) ||
                p.descricao.toLowerCase().contains(termo))
            .toList();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  flex: 2,
                  child: LabeledField(
                    label: 'Pasta de Exportação (USB / Carga)',
                    child: TextField(
                      controller: _pastaCtrl,
                      decoration: const InputDecoration(
                        suffixIcon: Icon(Icons.folder_open_rounded, size: 18),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: LabeledField(
                    label: 'Layout / Modelo',
                    child: DropdownButtonFormField<FabricanteBalanca>(
                      initialValue: _fabricante,
                      items: const [
                        DropdownMenuItem(
                          value: FabricanteBalanca.toledo,
                          child: Text('Toledo (ITENSAUT/TXINFO/TXRECEIT)'),
                        ),
                        DropdownMenuItem(
                          value: FabricanteBalanca.filizola,
                          child: Text('Filizola (CADTXT.TXT)'),
                        ),
                        DropdownMenuItem(
                          value: FabricanteBalanca.urano,
                          child: Text('Urano (URANO.TXT)'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _fabricante = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                PrimaryButton(
                  onPressed: _exportarArquivos,
                  icon: Icons.download_rounded,
                  label: 'Exportar Carga',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Text(
                          'Produtos de Balança (${filtrados.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 260,
                          height: 36,
                          child: TextField(
                            controller: _buscaCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'Filtrar por código ou descrição...',
                              prefixIcon: Icon(Icons.search_rounded, size: 18),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Atualizar Lista',
                          onPressed: _carregarProdutos,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _carregando
                        ? const Center(child: CircularProgressIndicator())
                        : filtrados.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.inventory_2_outlined,
                                      size: 48,
                                      color: AppColors.textMuted,
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Nenhum produto carregado',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Verifique a conexão com o banco Firebird ou clique em atualizar',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    SecondaryButton(
                                      onPressed: _carregarProdutos,
                                      icon: Icons.refresh_rounded,
                                      label: 'Sincronizar Agora',
                                    ),
                                  ],
                                ),
                              )
                            : SingleChildScrollView(
                                child: SizedBox(
                                  width: double.infinity,
                                  child: DataTable(
                                    headingRowHeight: 40,
                                    dataRowMinHeight: 44,
                                    dataRowMaxHeight: 44,
                                    columns: const [
                                      DataColumn(label: Text('Código')),
                                      DataColumn(label: Text('Descrição')),
                                      DataColumn(label: Text('Setor')),
                                      DataColumn(label: Text('Preço')),
                                      DataColumn(label: Text('Validade')),
                                      DataColumn(label: Text('Tipo')),
                                    ],
                                    rows: filtrados
                                        .map(
                                          (p) => DataRow(
                                            cells: [
                                              DataCell(Text('${p.codigoPLU}')),
                                              DataCell(Text(p.descricao)),
                                              DataCell(Text('${p.setor} (${p.nomeSetor})')),
                                              DataCell(Text('R\$ ${p.precoVenda.toStringAsFixed(2)}')),
                                              DataCell(Text('${p.validadeDias}d')),
                                              DataCell(Text(p.tipoVenda == TipoVendaPLU.peso ? 'Peso' : 'Unidade')),
                                            ],
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
