import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';
import '../../infrastructure/config/ini_config_repository.dart';
import '../../infrastructure/database/firebird_repository.dart';
import '../../infrastructure/protocols/other_protocols.dart';

class ConfigPage extends StatefulWidget {
  final AppConfig config;
  final IniConfigRepository configRepo;
  final BalancaDatabaseRepository dbRepo;
  final AppLogger logger;
  final VoidCallback onConfigSaved;

  const ConfigPage({
    super.key,
    required this.config,
    required this.configRepo,
    required this.dbRepo,
    required this.logger,
    required this.onConfigSaved,
  });

  @override
  State<ConfigPage> createState() => _ConfigPageState();
}

class _ConfigPageState extends State<ConfigPage> {
  // Banco
  late final TextEditingController _hostCtrl;
  late final TextEditingController _portaCtrl;
  late final TextEditingController _caminhoCtrl;
  late final TextEditingController _usuarioCtrl;
  late final TextEditingController _senhaCtrl;

  // Sistema & Agendamento
  late final TextEditingController _intervaloCtrl;
  late final TextEditingController _horarioCtrl;
  late bool _modoFila;
  late bool _minimizarBandeja;
  late bool _iniciarComWindows;
  late bool _agendamentoAtivo;

  // API REST & Telegram
  late bool _apiRestAtiva;
  late final TextEditingController _apiRestPortaCtrl;
  late bool _telegramAtivo;
  late final TextEditingController _telegramTokenCtrl;
  late final TextEditingController _telegramChatIdCtrl;

  @override
  void initState() {
    super.initState();
    final c = widget.config;
    _hostCtrl = TextEditingController(text: c.banco.host);
    _portaCtrl = TextEditingController(text: c.banco.porta.toString());
    _caminhoCtrl = TextEditingController(text: c.banco.caminho);
    _usuarioCtrl = TextEditingController(text: c.banco.usuario);
    _senhaCtrl = TextEditingController(text: c.banco.senha);

    _intervaloCtrl =
        TextEditingController(text: c.sistema.intervaloSegundos.toString());
    _horarioCtrl = TextEditingController(text: c.agendamento.horario);
    _modoFila = c.sistema.modoFila;
    _minimizarBandeja = c.sistema.minimizarBandeja;
    _iniciarComWindows = c.sistema.iniciarComWindows;
    _agendamentoAtivo = c.agendamento.ativo;

    _apiRestAtiva = c.apiRest.ativa;
    _apiRestPortaCtrl = TextEditingController(text: c.apiRest.porta.toString());
    _telegramAtivo = c.notificacoes.telegramAtivo;
    _telegramTokenCtrl =
        TextEditingController(text: c.notificacoes.telegramToken);
    _telegramChatIdCtrl =
        TextEditingController(text: c.notificacoes.telegramChatId);
  }

  void _salvarTudo() {
    final c = widget.config;
    c.banco.host = _hostCtrl.text.trim();
    c.banco.porta = int.tryParse(_portaCtrl.text.trim()) ?? 3050;
    c.banco.caminho = _caminhoCtrl.text.trim();
    c.banco.usuario = _usuarioCtrl.text.trim();
    c.banco.senha = _senhaCtrl.text;

    c.sistema.intervaloSegundos =
        int.tryParse(_intervaloCtrl.text.trim()) ?? 15;
    c.sistema.modoFila = _modoFila;
    c.sistema.minimizarBandeja = _minimizarBandeja;
    c.sistema.iniciarComWindows = _iniciarComWindows;

    c.agendamento.ativo = _agendamentoAtivo;
    c.agendamento.horario = _horarioCtrl.text.trim();

    c.apiRest.ativa = _apiRestAtiva;
    c.apiRest.porta = int.tryParse(_apiRestPortaCtrl.text.trim()) ?? 8085;

    c.notificacoes.telegramAtivo = _telegramAtivo;
    c.notificacoes.telegramToken = _telegramTokenCtrl.text.trim();
    c.notificacoes.telegramChatId = _telegramChatIdCtrl.text.trim();

    widget.configRepo.save(c);
    widget.logger.info('Todas as configurações foram salvas em ConfigBalanca.ini.');
    widget.onConfigSaved();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Configurações salvas com sucesso!')),
    );
  }

  Future<void> _testarConexaoBanco() async {
    final ok = await widget.dbRepo.testarConexao(widget.config.banco);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Parâmetros de banco válidos!'
            : 'Verifique o caminho do banco DADOS.FDB.'),
      ),
    );
  }

  Future<void> _abrirFormBalanca([ConfigBalanca? existente]) async {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final ipCtrl =
        TextEditingController(text: existente?.ip ?? '192.168.1.201');
    final portaCtrl =
        TextEditingController(text: (existente?.porta ?? 6500).toString());
    final setorCtrl =
        TextEditingController(text: (existente?.setor ?? 0).toString());
    final dllCtrl =
        TextEditingController(text: existente?.caminhoDLL ?? '');
    var fabricante = existente?.fabricante ?? FabricanteBalanca.toledo;
    var modelo = existente?.modelo ?? ModeloBalanca.toledoPrix5;
    var ativo = existente?.ativo ?? true;

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(existente == null ? 'Nova Balança' : 'Editar Balança'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nomeCtrl,
                    decoration: const InputDecoration(labelText: 'Nome'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<FabricanteBalanca>(
                    initialValue: fabricante,
                    decoration: const InputDecoration(labelText: 'Fabricante'),
                    items: FabricanteBalanca.values
                        .map((f) =>
                            DropdownMenuItem(value: f, child: Text(f.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlgState(() => fabricante = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<ModeloBalanca>(
                    initialValue: modelo,
                    decoration: const InputDecoration(labelText: 'Modelo'),
                    items: ModeloBalanca.values
                        .map((m) =>
                            DropdownMenuItem(value: m, child: Text(m.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlgState(() => modelo = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: ipCtrl,
                          decoration: const InputDecoration(labelText: 'IP'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: portaCtrl,
                          decoration: const InputDecoration(labelText: 'Porta'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: setorCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Setor (0=Todos)'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: dllCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Caminho DLL / Pasta de Carga (Fallback)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: const Text('Balança Ativa'),
                    value: ativo,
                    onChanged: (v) => setDlgState(() => ativo = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (confirmou == true) {
      setState(() {
        if (existente == null) {
          widget.config.balancas.add(
            ConfigBalanca(
              id: widget.config.balancas.length + 1,
              nome: nomeCtrl.text.trim().isEmpty
                  ? 'Balança ${widget.config.balancas.length + 1}'
                  : nomeCtrl.text.trim(),
              fabricante: fabricante,
              modelo: modelo,
              ip: ipCtrl.text.trim(),
              porta: int.tryParse(portaCtrl.text.trim()) ?? 6500,
              setor: int.tryParse(setorCtrl.text.trim()) ?? 0,
              ativo: ativo,
              caminhoDLL: dllCtrl.text.trim(),
            ),
          );
        } else {
          existente.nome = nomeCtrl.text.trim();
          existente.fabricante = fabricante;
          existente.modelo = modelo;
          existente.ip = ipCtrl.text.trim();
          existente.porta = int.tryParse(portaCtrl.text.trim()) ?? 6500;
          existente.setor = int.tryParse(setorCtrl.text.trim()) ?? 0;
          existente.ativo = ativo;
          existente.caminhoDLL = dllCtrl.text.trim();
        }
      });
      _salvarTudo();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                const Expanded(
                  child: TabBar(
                    isScrollable: true,
                    tabs: [
                      Tab(icon: Icon(Icons.scale), text: 'Balanças'),
                      Tab(icon: Icon(Icons.storage), text: 'Banco de Dados'),
                      Tab(icon: Icon(Icons.schedule), text: 'Sistema & Agenda'),
                      Tab(icon: Icon(Icons.api), text: 'API REST & Telegram'),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _salvarTudo,
                  icon: const Icon(Icons.save),
                  label: const Text('Salvar Tudo'),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: TabBarView(
                children: [
                  _buildTabBalancas(),
                  _buildTabBanco(),
                  _buildTabSistema(),
                  _buildTabIntegracoes(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBalancas() {
    final balancas = widget.config.balancas;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Balanças Cadastradas (${balancas.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => _abrirFormBalanca(),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar Balança'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: balancas.length,
              itemBuilder: (_, i) {
                final b = balancas[i];
                return Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.scale,
                      color: b.ativo ? Colors.indigo : Colors.grey,
                    ),
                    title: Text('${b.nome} (${b.ativo ? 'Ativa' : 'Inativa'})'),
                    subtitle: Text(
                      '${b.fabricante.label} • ${b.modelo.label} | ${b.ip}:${b.porta} | Setor: ${b.setor}'
                      '${b.caminhoDLL.isNotEmpty ? '\nPasta/DLL: ${b.caminhoDLL}' : ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Testar Conexão TCP',
                          icon: const Icon(Icons.network_check),
                          onPressed: () async {
                            final ok = await ProtocolFactory.create(b)
                                .testarConectividade();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(ok
                                    ? '${b.nome}: Online!'
                                    : '${b.nome}: Sem resposta em ${b.ip}:${b.porta}'),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Editar',
                          icon: const Icon(Icons.edit),
                          onPressed: () => _abrirFormBalanca(b),
                        ),
                        IconButton(
                          tooltip: 'Excluir',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            setState(() => balancas.removeAt(i));
                            _salvarTudo();
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBanco() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: _hostCtrl,
          decoration: const InputDecoration(labelText: 'Host Firebird'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _portaCtrl,
          decoration: const InputDecoration(labelText: 'Porta Firebird'),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _caminhoCtrl,
          decoration: const InputDecoration(labelText: 'Caminho DADOS.FDB'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _usuarioCtrl,
                decoration: const InputDecoration(labelText: 'Usuário'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: _senhaCtrl,
                decoration: const InputDecoration(labelText: 'Senha'),
                obscureText: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _testarConexaoBanco,
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Testar Parâmetros de Conexão'),
          ),
        ),
      ],
    );
  }

  Widget _buildTabSistema() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: _intervaloCtrl,
          decoration: const InputDecoration(
            labelText: 'Intervalo de Sincronização (segundos)',
          ),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Modo Fila (Incremental)'),
          value: _modoFila,
          onChanged: (v) => setState(() => _modoFila = v),
        ),
        SwitchListTile(
          title: const Text('Minimizar para Bandeja'),
          value: _minimizarBandeja,
          onChanged: (v) => setState(() => _minimizarBandeja = v),
        ),
        SwitchListTile(
          title: const Text('Iniciar com o Windows'),
          value: _iniciarComWindows,
          onChanged: (v) => setState(() => _iniciarComWindows = v),
        ),
        const Divider(height: 32),
        SwitchListTile(
          title: const Text('Agendamento de Carga Total Diária'),
          value: _agendamentoAtivo,
          onChanged: (v) => setState(() => _agendamentoAtivo = v),
        ),
        TextField(
          controller: _horarioCtrl,
          decoration: const InputDecoration(labelText: 'Horário (HH:MM)'),
        ),
      ],
    );
  }

  Widget _buildTabIntegracoes() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SwitchListTile(
          title: const Text('Micro-API REST Embutida Ativa'),
          value: _apiRestAtiva,
          onChanged: (v) => setState(() => _apiRestAtiva = v),
        ),
        TextField(
          controller: _apiRestPortaCtrl,
          decoration: const InputDecoration(labelText: 'Porta API REST (ex: 8085)'),
          keyboardType: TextInputType.number,
        ),
        const Divider(height: 32),
        SwitchListTile(
          title: const Text('Notificações Telegram Ativas'),
          value: _telegramAtivo,
          onChanged: (v) => setState(() => _telegramAtivo = v),
        ),
        TextField(
          controller: _telegramTokenCtrl,
          decoration: const InputDecoration(labelText: 'Telegram Bot Token'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _telegramChatIdCtrl,
          decoration: const InputDecoration(labelText: 'Telegram Chat ID'),
        ),
      ],
    );
  }
}
