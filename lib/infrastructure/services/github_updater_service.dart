import 'dart:convert';
import 'dart:io';
import '../../core/logging/app_logger.dart';

class UpdateCheckResult {
  final String currentVersion;
  final String? latestVersion;
  final String? releaseUrl;
  final String? downloadUrl;
  final bool hasUpdate;
  final String? error;

  UpdateCheckResult({
    required this.currentVersion,
    this.latestVersion,
    this.releaseUrl,
    this.downloadUrl,
    this.hasUpdate = false,
    this.error,
  });
}

class GitHubUpdaterService {
  static const String currentVersion = '1.0.3';
  static const String repoOwner = 'aurasistemas-up';
  static const String repoName = 'atualizabalanca';

  final AppLogger logger;
  final String logDirectory;

  GitHubUpdaterService({
    required this.logger,
    this.logDirectory = 'Logs',
  });

  Future<UpdateCheckResult> checkForUpdates() async {
    try {
      final client = HttpClient();
      final uri = Uri.parse(
        'https://api.github.com/repos/$repoOwner/$repoName/releases/latest',
      );
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'GoUp-AtualizaBalanca/$currentVersion');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      client.close();

      if (res.statusCode == 404) {
        _logUpdate('Nenhuma release publicada no GitHub ainda (versão atual v$currentVersion).');
        return UpdateCheckResult(currentVersion: currentVersion, hasUpdate: false);
      }

      if (res.statusCode != 200) {
        final msg = 'GitHub API retornou status ${res.statusCode}';
        _logUpdate('Falha ao verificar atualização: $msg');
        return UpdateCheckResult(currentVersion: currentVersion, error: msg);
      }

      final data = jsonDecode(body) as Map<String, dynamic>;
      final tag = (data['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^v'), '');
      final htmlUrl = data['html_url'] as String?;
      String? assetUrl;
      final assets = data['assets'] as List<dynamic>? ?? [];
      if (assets.isNotEmpty) {
        assetUrl = (assets.first as Map<String, dynamic>)['browser_download_url'] as String?;
      }

      final hasUpdate = tag.isNotEmpty && _isNewer(tag, currentVersion);
      if (hasUpdate) {
        _logUpdate('Nova versão disponível: v$tag (atual: v$currentVersion).');
        logger.info('Atualização disponível no GitHub: v$tag');
      } else {
        _logUpdate('Sistema atualizado na versão v$currentVersion.');
      }

      return UpdateCheckResult(
        currentVersion: currentVersion,
        latestVersion: tag,
        releaseUrl: htmlUrl,
        downloadUrl: assetUrl ?? htmlUrl,
        hasUpdate: hasUpdate,
      );
    } catch (e) {
      _logUpdate('Erro ao verificar atualizações: $e');
      return UpdateCheckResult(currentVersion: currentVersion, error: e.toString());
    }
  }

  Future<void> openReleasePage(String url) async {
    _logUpdate('Abrindo página de atualização: $url');
    if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', '', url]);
    }
  }

  bool _isNewer(String remote, String local) {
    final r = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final l = local.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final rv = i < r.length ? r[i] : 0;
      final lv = i < l.length ? l[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }

  void _logUpdate(String message) {
    try {
      final dir = Directory(logDirectory);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final file = File('${dir.path}${Platform.pathSeparator}Atualizacoes.log');
      final now = DateTime.now().toIso8601String();
      file.writeAsStringSync('[$now] $message\r\n', mode: FileMode.append);
    } catch (_) {}
  }
}
