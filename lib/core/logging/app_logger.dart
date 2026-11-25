import 'dart:async';
import 'dart:io';

class LogEntry {
  final DateTime timestamp;
  final String nivel;
  final String mensagem;

  LogEntry({
    required this.timestamp,
    required this.nivel,
    required this.mensagem,
  });

  String get formattedTime =>
      '${timestamp.hour.toString().padLeft(2, '0')}:'
      '${timestamp.minute.toString().padLeft(2, '0')}:'
      '${timestamp.second.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'nivel': nivel,
        'mensagem': mensagem,
      };
}

class AppLogger {
  final _controller = StreamController<LogEntry>.broadcast();
  final List<LogEntry> _entries = [];
  final String? logDirectory;

  AppLogger({this.logDirectory});

  Stream<LogEntry> get stream => _controller.stream;
  List<LogEntry> get entries => List.unmodifiable(_entries);

  void log(String nivel, String mensagem) {
    final entry = LogEntry(
      timestamp: DateTime.now(),
      nivel: nivel,
      mensagem: mensagem,
    );
    _entries.insert(0, entry);
    if (_entries.length > 500) {
      _entries.removeLast();
    }
    _controller.add(entry);
    _writeToFile(entry);
  }

  void info(String mensagem) => log('INFO', mensagem);
  void warn(String mensagem) => log('WARN', mensagem);
  void error(String mensagem) => log('ERRO', mensagem);
  void success(String mensagem) => log('OK', mensagem);

  void _writeToFile(LogEntry entry) {
    if (logDirectory == null || logDirectory!.isEmpty) return;
    try {
      final dir = Directory(logDirectory!);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final dateStr =
          '${entry.timestamp.year}-${entry.timestamp.month.toString().padLeft(2, '0')}-${entry.timestamp.day.toString().padLeft(2, '0')}';
      final file = File('${dir.path}${Platform.pathSeparator}AtualizaBalanca_$dateStr.log');
      file.writeAsStringSync(
        '[${entry.formattedTime}] [${entry.nivel}] ${entry.mensagem}\r\n',
        mode: FileMode.append,
      );
    } catch (_) {
      // Ignora erro de escrita em disco para não interromper operação
    }
  }

  void dispose() {
    _controller.close();
  }
}
