import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';
import '../../infrastructure/config/ini_config_repository.dart';
import '../../infrastructure/database/firebird_repository.dart';
import '../../infrastructure/protocols/other_protocols.dart';
import '../../infrastructure/services/github_updater_service.dart';
import '../../infrastructure/services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'config_page.dart';
import 'produtos_page.dart';

class DashboardPage extends StatefulWidget {
  final AppConfig config;
  final IniConfigRepository configRepo;
  final BalancaDatabaseRepository dbRepo;
  final SyncService syncService;
  final AppLogger logger;

  const DashboardPage({
    super.key,
    required this.config,
    required this.configRepo,
    required this.dbRepo,
    required this.syncService,
    required this.logger,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  bool _sincronizando = false;
  String _filtroLog = 'Todos';
  late final GitHubUpdaterService _updater;
  UpdateCheckResult? _updateResult;
  bool _verificandoUpdate = false;

  @override
  void initState() {
    super.initState();
    _updater = GitHubUpdaterService(logger: widget.logger);
    _verificarAtualizacoes();
  }

  Future<void> _verificarAtualizacoes() async {
    if (_verificandoUpdate) return;
    setState(() => _verificandoUpdate = true);
    final res = await _updater.checkForUpdates();
    if (mounted) {
      setState(() {
        _updateResult = res;
        _verificandoUpdate = false;
      });
    }
  }

  Future<void> _dispararCarga(bool total) async {
    if (_sincronizando) return;
    setState(() => _sincronizando = true);
    try {
      await widget.syncService.sincronizarAgora(cargaTotal: total);
    } catch (e) {
      widget.logger.error('Erro na sincronização: $e');
    } finally {
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  void _toggleMonitoramento() {
    setState(() {
      if (widget.syncService.isRunning) {
        widget.syncService.parar();
        widget.logger.warn('Monitoramento pausado pelo usuário.');
      } else {
        widget.syncService.iniciar();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildTopbar(),
          Expanded(
            child: Row(
              children: [
                _buildSidebar(),
                Expanded(
                  child: IndexedStack(
                    index: _selectedIndex,
                    children: [
                      _buildMonitorView(),
                      ProdutosPage(
                        config: widget.config,
                        dbRepo: widget.dbRepo,
                        logger: widget.logger,
                      ),
                      ConfigPage(
                        config: widget.config,
                        configRepo: widget.configRepo,
                        dbRepo: widget.dbRepo,
                        logger: widget.logger,
                        onConfigSaved: () => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildTopbar() {
    final running = widget.syncService.isRunning;
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: File('app_icon.png').existsSync()
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(File('app_icon.png'), fit: BoxFit.cover),
                  )
                : const Icon(Icons.scale_rounded, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aura Carga • GoUp Sistemas',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                'Sincronização Direta TCP/IP & Automação Comercial',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const Spacer(),
          PrimaryButton(
            onPressed: _toggleMonitoramento,
            color: running ? AppColors.error : AppColors.success,
            icon: running ? Icons.stop_rounded : Icons.play_arrow_rounded,
            label: running ? 'Parar Auto' : 'Iniciar Auto',
          ),
          const SizedBox(width: 8),
          SecondaryButton(
            onPressed: _sincronizando ? null : () => _dispararCarga(false),
            icon: Icons.refresh_rounded,
            label: 'Carga Parcial',
          ),
          const SizedBox(width: 8),
          SecondaryButton(
            onPressed: _sincronizando ? null : () => _dispararCarga(true),
            icon: Icons.cloud_upload_outlined,
            label: 'Carga Total',
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    const items = [
      (Icons.dashboard_outlined, Icons.dashboard_rounded, 'Monitor'),
      (Icons.inventory_2_outlined, Icons.inventory_2_rounded, 'Produtos'),
      (Icons.settings_outlined, Icons.settings_rounded, 'Configurações'),
    ];
    return Container(
      width: 84,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++)
            _SidebarItem(
              icon: _selectedIndex == i ? items[i].$2 : items[i].$1,
              label: items[i].$3,
              selected: _selectedIndex == i,
              onTap: () => setState(() => _selectedIndex = i),
            ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _verificandoUpdate
                ? 'Versão v${GitHubUpdaterService.currentVersion} • Verificando atualizações...'
                : _updateResult?.hasUpdate == true
                    ? 'Versão v${GitHubUpdaterService.currentVersion} • Nova versão v${_updateResult!.latestVersion} disponível'
                    : 'Versão v${GitHubUpdaterService.currentVersion} • Sistema atualizado',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const Spacer(),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _verificandoUpdate ? null : _verificarAtualizacoes,
            child: const Text(
              '↻ Verificar atualizações',
              style: TextStyle(fontSize: 11, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonitorView() {
    final balancas = widget.config.balancas;
    final ativas = balancas.where((b) => b.ativo).length;
    final onlineCount = balancas.where((b) => b.online).length;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              KpiCard(
                icon: Icons.scale_rounded,
                color: AppColors.primary,
                label: 'Balanças ($ativas ativas)',
                value: '${balancas.length}',
              ),
              const SizedBox(width: 16),
              KpiCard(
                icon: Icons.wifi_tethering_rounded,
                color: AppColors.success,
                label: 'Online',
                value: '$onlineCount / ${balancas.length}',
                trailing: onlineCount > 0 ? StatusBadge.online() : StatusBadge.offline(),
              ),
              const SizedBox(width: 16),
              KpiCard(
                icon: Icons.api_rounded,
                color: Colors.deepPurple,
                label: 'API REST',
                value: widget.config.apiRest.ativa
                    ? 'Porta ${widget.config.apiRest.porta}'
                    : 'Desativada',
              ),
              const SizedBox(width: 16),
              KpiCard(
                icon: Icons.schedule_rounded,
                color: AppColors.warning,
                label: 'Carga Agendada',
                value: widget.config.agendamento.ativo
                    ? widget.config.agendamento.horario
                    : 'Desativado',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(title: 'Balanças Configuradas'),
                      const SizedBox(height: 10),
                      Expanded(
                        child: balancas.isEmpty
                            ? const Center(child: Text('Nenhuma balança cadastrada.'))
                            : ListView.separated(
                                itemCount: balancas.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (_, i) => _buildBalancaCard(balancas[i]),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 6,
                  child: _buildConsoleLogs(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalancaCard(ConfigBalanca b) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: b.online ? AppColors.success : AppColors.error,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.nome,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${b.fabricante.label} • ${b.modelo.label} | ${b.ip}:${b.porta} | Setor ${b.setor}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Testar Conexão TCP',
            icon: const Icon(Icons.network_check_rounded, size: 18),
            onPressed: () async {
              final ok = await ProtocolFactory.create(b).testarConectividade();
              setState(() => b.online = ok);
              widget.logger.log(
                ok ? 'OK' : 'WARN',
                '[${b.nome}] Teste TCP ${b.ip}:${b.porta}: ${ok ? 'Online' : 'Sem resposta'}',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildConsoleLogs() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        color: AppColors.consoleBg,
        child: Column(
          children: [
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              color: AppColors.consoleHeader,
              child: Row(
                children: [
                  const Text(
                    'Console de Logs',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 16),
                  ChoiceChip(
                    label: const Text('Todos', style: TextStyle(fontSize: 11)),
                    selected: _filtroLog == 'Todos',
                    onSelected: (_) => setState(() => _filtroLog = 'Todos'),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Erros', style: TextStyle(fontSize: 11)),
                    selected: _filtroLog == 'ERRO',
                    onSelected: (_) => setState(() => _filtroLog = 'ERRO'),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Copiar Logs',
                    icon: const Icon(Icons.copy_rounded, size: 15, color: Colors.white70),
                    onPressed: () {
                      final text = widget.logger.entries
                          .map((e) => '[${e.formattedTime}] [${e.nivel}] ${e.mensagem}')
                          .join('\n');
                      Clipboard.setData(ClipboardData(text: text));
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<LogEntry>(
                stream: widget.logger.stream,
                builder: (context, snapshot) {
                  final entries = widget.logger.entries
                      .where((e) => _filtroLog == 'Todos' || e.nivel == 'ERRO')
                      .toList();
                  if (entries.isEmpty) {
                    return const Center(
                      child: Text(
                        'Aguardando eventos...',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: entries.length,
                    itemBuilder: (_, i) {
                      final e = entries[i];
                      final color = switch (e.nivel) {
                        'OK' => Colors.greenAccent,
                        'ERRO' => Colors.redAccent,
                        'WARN' => Colors.amberAccent,
                        _ => Colors.lightBlueAccent,
                      };
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '[${e.formattedTime}] [${e.nivel}] ${e.mensagem}',
                          style: TextStyle(
                            fontFamily: 'Consolas',
                            fontSize: 12,
                            color: color,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
