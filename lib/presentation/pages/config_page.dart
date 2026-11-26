import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';
import '../../infrastructure/config/ini_config_repository.dart';
import '../../infrastructure/database/firebird_repository.dart';
import '../../infrastructure/protocols/other_protocols.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';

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
  late final TextEditingController _hostCtrl;
  late final TextEditingController _portaCtrl;
  late final TextEditingController _caminhoCtrl;
  late final TextEditingController _usuarioCtrl;
  late final TextEditingController _senhaCtrl;
  bool? _testeBancoOk;

  late final TextEditingController _intervaloCtrl;
  late final TextEditingController _horarioCtrl;
  late bool _modoFila;
  late bool _minimizarBandeja;
  late bool _iniciarComWindows;
  late bool _agendamentoAtivo;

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
      const SnackBar(content: Text('Alterações salvas com sucesso!')),
    );
  }

  Future<void> _testarConexaoBanco() async {
    final ok = await widget.dbRepo.testarConexao(widget.config.banco);
    if (mounted) setState(() => _testeBancoOk = ok);
  }

  Future<void> _abrirFormBalanca([ConfigBalanca? existente]) async {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final ipCtrl =
        TextEditingController(text: existente?.ip ?? '192.168.1.201');
    final portaCtrl =
        TextEditingController(text: (existente?.porta ?? 6500).toString());
    final setorCtrl =
        TextEditingController(text: (existente?.setor ?? 0).toString());
    final dllCtrl = TextEditingController(text: existente?.caminhoDLL ?? '');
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
                  LabeledField(
                    label: 'Nome',
                    child: TextField(controller: nomeCtrl),
                  ),
                  const SizedBox(height: 10),
                  LabeledField(
                    label: 'Fabricante',
                    child: DropdownButtonFormField<FabricanteBalanca>(
                      initialValue: fabricante,
                      items: FabricanteBalanca.values
                          .map((f) => DropdownMenuItem(value: f, child: Text(f.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => fabricante = v);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  LabeledField(
                    label: 'Modelo',
                    child: DropdownButtonFormField<ModeloBalanca>(
                      initialValue: modelo,
                      items: ModeloBalanca.values
                          .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => modelo = v);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: LabeledField(label: 'IP', child: TextField(controller: ipCtrl)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LabeledField(
                          label: 'Porta',
                          child: TextField(
                            controller: portaCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LabeledField(
                          label: 'Setor (0=Todos)',
                          child: TextField(
                            controller: setorCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LabeledField(
                    label: 'Caminho DLL / Pasta de Carga',
                    child: TextField(controller: dllCtrl),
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
            PrimaryButton(
              onPressed: () => Navigator.pop(ctx, true),
              icon: Icons.save_rounded,
              label: 'Salvar',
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    dividerColor: Colors.transparent,
                    tabs: [
                      Tab(text: 'Balanças'),
                      Tab(text: 'Banco de Dados'),
                      Tab(text: 'Sistema & Agenda'),
                      Tab(text: 'API REST & Telegram'),
                    ],
                  ),
                ),
                PrimaryButton(
                  onPressed: _salvarTudo,
                  icon: Icons.save_rounded,
                  label: 'Salvar Alterações',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildTabBalancas(),
                _buildFormWrapper(_buildTabBanco()),
                _buildFormWrapper(_buildTabSistema()),
                _buildFormWrapper(_buildTabIntegracoes()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormWrapper(Widget child) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: child,
        ),
      ),
    );
  }

  Widget _buildTabBalancas() {
    final balancas = widget.config.balancas;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          SectionHeader(
            title: 'Balanças Cadastradas (${balancas.length})',
            trailing: PrimaryButton(
              onPressed: () => _abrirFormBalanca(),
              icon: Icons.add_rounded,
              label: 'Adicionar Balança',
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              itemCount: balancas.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final b = balancas[i];
                return AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.scale_rounded,
                        color: b.ativo ? AppColors.primary : AppColors.textMuted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${b.nome} (${b.ativo ? 'Ativa' : 'Inativa'})',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${b.fabricante.label} • ${b.modelo.label} | ${b.ip}:${b.porta} | Setor ${b.setor}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Testar Conexão',
                        icon: const Icon(Icons.network_check_rounded, size: 18),
                        onPressed: () async {
                          final ok = await ProtocolFactory.create(b).testarConectividade();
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
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _abrirFormBalanca(b),
                      ),
                      IconButton(
                        tooltip: 'Excluir',
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () {
                          setState(() => balancas.removeAt(i));
                          _salvarTudo();
                        },
                      ),
                    ],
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Conexão Firebird (Read-Only)'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: LabeledField(label: 'Host Firebird', child: TextField(controller: _hostCtrl)),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 1,
                child: LabeledField(
                  label: 'Porta',
                  child: TextField(
                    controller: _portaCtrl,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LabeledField(
            label: 'Caminho DADOS.FDB',
            child: TextField(
              controller: _caminhoCtrl,
              decoration: const InputDecoration(
                suffixIcon: Icon(Icons.folder_open_rounded, size: 18),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: LabeledField(label: 'Usuário', child: TextField(controller: _usuarioCtrl)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LabeledField(
                  label: 'Senha',
                  child: TextField(controller: _senhaCtrl, obscureText: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SecondaryButton(
                onPressed: _testarConexaoBanco,
                icon: Icons.check_circle_outline_rounded,
                label: 'Testar Parâmetros de Conexão',
              ),
              const SizedBox(width: 12),
              if (_testeBancoOk != null)
                StatusBadge(
                  label: _testeBancoOk! ? 'Conexão OK' : 'Falha na conexão',
                  color: _testeBancoOk! ? AppColors.success : AppColors.error,
                  backgroundColor:
                      _testeBancoOk! ? AppColors.successSoft : AppColors.errorSoft,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSistema() {
    return Column(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Comportamento do Serviço'),
              const SizedBox(height: 16),
              LabeledField(
                label: 'Intervalo de Sincronização (segundos)',
                child: TextField(
                  controller: _intervaloCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                title: const Text('Modo Fila (Incremental)'),
                value: _modoFila,
                onChanged: (v) => setState(() => _modoFila = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Minimizar para Bandeja'),
                value: _minimizarBandeja,
                onChanged: (v) => setState(() => _minimizarBandeja = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Iniciar com o Windows'),
                value: _iniciarComWindows,
                onChanged: (v) => setState(() => _iniciarComWindows = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Agendamento Automático'),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                title: const Text('Agendamento de Carga Total Diária'),
                value: _agendamentoAtivo,
                onChanged: (v) => setState(() => _agendamentoAtivo = v),
              ),
              const SizedBox(height: 8),
              LabeledField(
                label: 'Horário (HH:MM)',
                child: TextField(controller: _horarioCtrl),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabIntegracoes() {
    return Column(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Micro-API REST Embutida'),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                title: const Text('API REST Ativa'),
                value: _apiRestAtiva,
                onChanged: (v) => setState(() => _apiRestAtiva = v),
              ),
              const SizedBox(height: 8),
              LabeledField(
                label: 'Porta API REST (ex: 8085)',
                child: TextField(
                  controller: _apiRestPortaCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Notificações Telegram'),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                title: const Text('Notificações Telegram Ativas'),
                value: _telegramAtivo,
                onChanged: (v) => setState(() => _telegramAtivo = v),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: LabeledField(
                      label: 'Telegram Bot Token',
                      child: TextField(controller: _telegramTokenCtrl),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledField(
                      label: 'Telegram Chat ID',
                      child: TextField(controller: _telegramChatIdCtrl),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
