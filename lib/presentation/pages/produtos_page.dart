import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';
import '../../infrastructure/database/firebird_repository.dart';
import '../../infrastructure/protocols/other_protocols.dart';
import '../../infrastructure/protocols/toledo_protocol.dart';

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
      if (nut.isNotEmpty) {
        File('$pasta${sep}TXINFO.TXT').writeAsBytesSync(nut);
      }
      final rec = ToledoLayoutGenerator.gerarBytesReceitas(_produtos);
      if (rec.isNotEmpty) {
        File('$pasta${sep}TXRECEIT.TXT').writeAsBytesSync(rec);
      }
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
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _pastaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Pasta de Exportação (USB / Carga)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<FabricanteBalanca>(
                    value: _fabricante,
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
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _exportarArquivos,
                    icon: const Icon(Icons.file_download),
                    label: const Text('Exportar Carga'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Produtos de Balança (${_produtos.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              IconButton(
                onPressed: _carregarProdutos,
                icon: const Icon(Icons.refresh),
                tooltip: 'Atualizar Lista',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _produtos.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhum produto carregado do banco Firebird.',
                            style: TextStyle(color: Colors.black54),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _produtos.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          itemBuilder: (_, i) {
                            final p = _produtos[i];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.indigo.shade50,
                                foregroundColor: Colors.indigo.shade700,
                                child: Text(
                                  '${p.codigoPLU}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(
                                p.descricao,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                'Setor: ${p.setor} (${p.nomeSetor}) • Validade: ${p.validadeDias}d',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.teal.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'R\$ ${p.precoVenda.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.teal.shade800,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
