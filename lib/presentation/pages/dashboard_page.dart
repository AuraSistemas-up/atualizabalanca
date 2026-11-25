import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/balanca_entities.dart';
import '../../infrastructure/config/ini_config_repository.dart';
import '../../infrastructure/database/firebird_repository.dart';
import '../../infrastructure/protocols/other_protocols.dart';
import '../../infrastructure/services/github_updater_service.dart';
import '../../infrastructure/services/sync_service.dart';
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
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.scale_rounded, color: cs.primary, size: 22),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GoUp Sistemas • AtualizaBalança',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Sincronização Direta TCP/IP & Automação Comercial',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ],
        ),
        actions: [
          FilledButton.icon(
            onPressed: _toggleMonitoramento,
            style: FilledButton.styleFrom(
              backgroundColor:
                  widget.syncService.isRunning ? Colors.amber.shade700 : Colors.teal.shade600,
            ),
            icon: Icon(widget.syncService.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
            label: Text(widget.syncService.isRunning ? 'Pausar Auto' : 'Iniciar Auto'),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _sincronizando ? null : () => _dispararCarga(false),
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: const Text('Carga Parcial'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _sincronizando ? null : () => _dispararCarga(true),
            icon: _sincronizando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.cloud_upload_rounded, size: 18),
            label: const Text('Carga Total'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            backgroundColor: Colors.white,
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            labelType: NavigationRailLabelType.all,
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: Text('Monitor'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2_rounded),
                label: Text('Produtos'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: Text('Configurações'),
              ),
            ],
          ),
          const VerticalDivider(width: 1, color: Color(0xFFE2E8F0)),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                _buildMonitorView(context),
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
      bottomNavigationBar: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Row(
          children: [
            const Text(
              'Versão v${GitHubUpdaterService.currentVersion}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
            ),
            const SizedBox(width: 12),
            if (_verificandoUpdate)
              const Text(
                'Verificando atualizações no GitHub...',
                style: TextStyle(fontSize: 12, color: Colors.black45),
              )
            else if (_updateResult?.hasUpdate == true)
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                ),
                onPressed: () {
                  final url = _updateResult?.downloadUrl ?? _updateResult?.releaseUrl;
                  if (url != null) _updater.openReleasePage(url);
                },
                icon: const Icon(Icons.system_update_alt_rounded, size: 15, color: Colors.indigo),
                label: Text(
                  'Nova versão v${_updateResult!.latestVersion} disponível! Clique para atualizar',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              )
            else
              const Text(
                '• Sistema atualizado',
                style: TextStyle(fontSize: 12, color: Colors.teal),
              ),
            const Spacer(),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
              ),
              onPressed: _verificandoUpdate ? null : _verificarAtualizacoes,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text('Verificar atualizações', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonitorView(BuildContext context) {
    final balancas = widget.config.balancas;
    final onlineCount = balancas.where((b) => b.online).length;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              _StatCard(
                icon: Icons.scale_rounded,
                color: Colors.indigo,
                label: 'Balanças',
                value: '${balancas.length} (${balancas.where((b) => b.ativo).length} ativas)',
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon: Icons.wifi_tethering_rounded,
                color: Colors.teal,
                label: 'Online',
                value: '$onlineCount / ${balancas.length}',
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon: Icons.api_rounded,
                color: Colors.deepPurple,
                label: 'API REST',
                value: widget.config.apiRest.ativa
                    ? 'Porta ${widget.config.apiRest.porta}'
                    : 'Desativada',
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon: Icons.schedule_rounded,
                color: Colors.orange.shade700,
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
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Balanças Configuradas',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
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
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Console de Logs em Tempo Real',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: StreamBuilder<LogEntry>(
                            stream: widget.logger.stream,
                            builder: (context, snapshot) {
                              final entries = widget.logger.entries;
                              if (entries.isEmpty) {
                                return const Center(
                                  child: Text(
                                    'Aguardando eventos...',
                                    style: TextStyle(color: Colors.white54),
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
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Row(
          children: [
            const Text(
              'Versão v${GitHubUpdaterService.currentVersion}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
            ),
            const SizedBox(width: 12),
            if (_verificandoUpdate)
              const Text(
                'Verificando atualizações no GitHub...',
                style: TextStyle(fontSize: 12, color: Colors.black45),
              )
            else if (_updateResult?.hasUpdate == true)
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                ),
                onPressed: () {
                  final url = _updateResult?.downloadUrl ?? _updateResult?.releaseUrl;
                  if (url != null) _updater.openReleasePage(url);
                },
                icon: const Icon(Icons.system_update_alt_rounded, size: 15, color: Colors.indigo),
                label: Text(
                  'Nova versão v${_updateResult!.latestVersion} disponível! Clique para atualizar',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              )
            else
              const Text(
                '• Sistema atualizado',
                style: TextStyle(fontSize: 12, color: Colors.teal),
              ),
            const Spacer(),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
              ),
              onPressed: _verificandoUpdate ? null : _verificarAtualizacoes,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text('Verificar atualizações', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalancaCard(ConfigBalanca b) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: b.online ? Colors.green.shade50 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.scale_rounded,
              color: b.online ? Colors.green.shade700 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.nome,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  '${b.fabricante.label} • ${b.modelo.label} | ${b.ip}:${b.porta} (Setor ${b.setor})',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                if (b.ultimoLog.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    b.ultimoLog,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Testar Conexão TCP',
            icon: const Icon(Icons.network_check_rounded),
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
      bottomNavigationBar: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Row(
          children: [
            const Text(
              'Versão v${GitHubUpdaterService.currentVersion}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
            ),
            const SizedBox(width: 12),
            if (_verificandoUpdate)
              const Text(
                'Verificando atualizações no GitHub...',
                style: TextStyle(fontSize: 12, color: Colors.black45),
              )
            else if (_updateResult?.hasUpdate == true)
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                ),
                onPressed: () {
                  final url = _updateResult?.downloadUrl ?? _updateResult?.releaseUrl;
                  if (url != null) _updater.openReleasePage(url);
                },
                icon: const Icon(Icons.system_update_alt_rounded, size: 15, color: Colors.indigo),
                label: Text(
                  'Nova versão v${_updateResult!.latestVersion} disponível! Clique para atualizar',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              )
            else
              const Text(
                '• Sistema atualizado',
                style: TextStyle(fontSize: 12, color: Colors.teal),
              ),
            const Spacer(),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
              ),
              onPressed: _verificandoUpdate ? null : _verificarAtualizacoes,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text('Verificar atualizações', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
