import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_service.dart';
import '../performance.dart';
import '../tv_focus.dart';
import 'platform_system.dart';

/// Logical key ids reported by Flutter for Android keys it has no entry for:
/// they arrive as `base + Android key code`.
const _logicalKeyBase = 0x1100000000;

const _androidKeyLabels = <int, String>{
  3: 'HOME',
  4: 'BACK',
  19: 'UP',
  20: 'DOWN',
  21: 'LEFT',
  22: 'RIGHT',
  23: 'OK',
  24: 'VOL+',
  25: 'VOL-',
  26: 'POWER',
  66: 'ENTER',
  82: 'MENU',
  83: 'NOTIFICATIONS',
  84: 'SEARCH',
  85: 'PLAY/PAUSE',
  86: 'STOP',
  87: 'NEXT',
  88: 'PREVIOUS',
  89: 'REWIND',
  90: 'FORWARD',
  91: 'MUTE',
  126: 'PLAY',
  127: 'PAUSE',
  164: 'VOLUME MUTE',
  165: 'INFO',
  166: 'CHANNEL+',
  167: 'CHANNEL-',
  170: 'TV',
  176: 'SETTINGS',
  177: 'TV POWER',
  178: 'TV INPUT',
  183: 'RED',
  184: 'GREEN',
  185: 'YELLOW',
  186: 'BLUE',
  187: 'RECENT',
};

const _hidLabels = <int, String>{
  0x000c006f: 'BRIGHTNESS+',
  0x000c0070: 'BRIGHTNESS-',
  0x000c00b3: 'FORWARD',
  0x000c00b4: 'REWIND',
  0x000c00b5: 'NEXT',
  0x000c00b6: 'PREVIOUS',
  0x000c00cd: 'PLAY/PAUSE',
  0x000c00e2: 'MUTE',
  0x000c0221: 'SEARCH',
  0x000c0223: 'HOME',
  0x000c0224: 'BACK',
};

/// Readable name for a stored remote key code, so the dialog shows `RED` or
/// `HID 0x000c00cd` instead of a bare integer.
String remoteKeyLabel(int code) {
  if (code <= 0) return '-';
  if (_hidLabels[code] case final label?) return label;
  if (code >= _logicalKeyBase && code < _logicalKeyBase + 0x400) {
    final keyCode = code - _logicalKeyBase;
    return _androidKeyLabels[keyCode] ?? 'KEY $keyCode';
  }
  final hex = code.toRadixString(16).toUpperCase().padLeft(8, '0');
  return 'HID 0x$hex';
}

/// Rename inputs or hide them from the quick access row.
class InputsDialog extends StatefulWidget {
  const InputsDialog({super.key, required this.english, this.system = const PlatformSystem()});

  final bool english;
  final PlatformSystem system;

  @override
  State<InputsDialog> createState() => _InputsDialogState();
}

class _InputsDialogState extends State<InputsDialog> {
  // The dialog is rebuilt after every rename or hide, so the firmware list is
  // requested once per opening instead of on each rebuild.
  late Future<List<SignalInput>> _inputs = widget.system.inputs();

  String t(String ru, String en) => widget.english ? en : ru;

  @override
  void didUpdateWidget(covariant InputsDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.system, widget.system)) _inputs = widget.system.inputs();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    return AlertDialog(
      title: Text(t('Источники сигнала', 'TV inputs')),
      content: SizedBox(
        width: 520,
        child: FutureBuilder<List<SignalInput>>(
          future: _inputs,
          builder: (context, snapshot) {
            final inputs = snapshot.data ?? const <SignalInput>[];
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Text(t('Чтение входов…', 'Reading TV inputs…'));
            }
            if (inputs.isEmpty) {
              return Text(
                t(
                  'Android не сообщает о доступных входах: прошивка держит их внутри своего приложения.',
                  'Android reports no inputs: this firmware keeps them inside its own app.',
                ),
              );
            }
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final input in inputs)
                    _InputRow(
                      input: input,
                      label: settings.inputLabels[input.id] ?? '',
                      visible: !settings.hiddenInputs.contains(input.id),
                      english: widget.english,
                      onSave: (value, visible) {
                        unawaited(settings.setInputLabel(input.id, value));
                        unawaited(settings.setInputHidden(input.id, !visible));
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Закрыть', 'Close')))],
    );
  }
}

class _InputRow extends StatefulWidget {
  const _InputRow({
    required this.input,
    required this.label,
    required this.visible,
    required this.english,
    required this.onSave,
  });

  final SignalInput input;
  final String label;
  final bool visible;
  final bool english;
  final void Function(String label, bool visible) onSave;

  @override
  State<_InputRow> createState() => _InputRowState();
}

class _InputRowState extends State<_InputRow> {
  late final TextEditingController _controller = TextEditingController(text: widget.label);
  late bool _visible = widget.visible;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            decoration: InputDecoration(
              isDense: true,
              labelText: widget.input.label,
              hintText: widget.english ? 'Custom name' : 'Своё название',
            ),
            onSubmitted: (value) => widget.onSave(value, _visible),
          ),
        ),
        const SizedBox(width: 12),
        TvFocusRegion(
          child: Switch(
            value: _visible,
            onChanged: (value) {
              setState(() => _visible = value);
              widget.onSave(_controller.text, value);
            },
          ),
        ),
      ],
    ),
  );
}

/// The exact ADB command for the rare firmware where nothing else assigns HOME.
class AdbHomeDialog extends StatelessWidget {
  const AdbHomeDialog({
    super.key,
    required this.english,
    this.component = 'com.litetv.launcher.global/com.litetv.launcher.MainActivity',
  });

  final bool english;
  final String component;

  @override
  Widget build(BuildContext context) {
    final command = 'adb shell cmd package set-home-activity $component';
    return AlertDialog(
      title: Text(english ? 'ADB command for HOME' : 'Команда ADB для HOME'),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              english
                  ? 'Use this only when the system dialog never offers LiteTV. Enable USB debugging, connect a computer and run:'
                  : 'Используйте, только если системный диалог не предлагает LiteTV. Включите отладку по USB, подключите компьютер и выполните:',
            ),
            const SizedBox(height: 12),
            SelectableText(command, style: const TextStyle(fontFamily: 'monospace')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(english ? 'Close' : 'Закрыть')),
        FilledButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: command));
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(english ? 'Copy command' : 'Скопировать команду'),
        ),
      ],
    );
  }
}

/// A plain-text report users can paste into an issue.
class DiagnosticsDialog extends StatefulWidget {
  const DiagnosticsDialog({super.key, required this.english, this.system = const PlatformSystem()});

  final bool english;
  final PlatformSystem system;

  @override
  State<DiagnosticsDialog> createState() => _DiagnosticsDialogState();
}

class _DiagnosticsDialogState extends State<DiagnosticsDialog> {
  // Collected once: the dialog is rebuilt while the report is copied.
  late final Future<String> _reportFuture = _report(context.read<SettingsService>());

  /// Present only inside the launcher; the dialog stays usable on its own.
  PerformanceController? get _performance {
    try {
      return context.read<PerformanceController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  String t(String ru, String en) => widget.english ? en : ru;

  Future<String> _report(SettingsService settings) async {
    final buffer = StringBuffer();
    try {
      final report = await widget.system.report();
      buffer.writeln('model: ${report.model}');
      buffer.writeln('sdk: ${report.sdk}');
      buffer.writeln('abis: ${report.abis.join(', ')}');
      buffer.writeln('isHome: ${report.isHome}');
      buffer.writeln('home: ${report.homeComponent ?? 'unknown'}');
      buffer.writeln('previousHome: ${report.previousHomeComponent ?? 'none'}');
    } on PlatformException {
      buffer.writeln('device report: unavailable');
    }
    try {
      final inputs = await widget.system.inputs();
      buffer.writeln('inputs: ${inputs.isEmpty ? 'none' : inputs.map((i) => '${i.kind}:${i.label}').join(' | ')}');
    } on PlatformException {
      buffer.writeln('inputs: unavailable');
    }
    buffer.writeln('inputMode: ${settings.inputMode}');
    buffer.writeln('hiddenInputs: ${settings.hiddenInputs.length}');
    buffer.writeln('remoteKeys: ${settings.keyMap.length}');
    final performance = _performance;
    if (performance != null) {
      buffer.writeln(
        'profile: ${performance.active.id} (${performance.automatic ? 'auto' : 'manual'}, '
        '${performance.capabilities.memoryClassMb} MB heap'
        '${performance.capabilities.lowRam ? ', low ram' : ''})',
      );
      buffer.writeln('imageCache: ${performance.limits.imageCacheBytes >> 20} MB');
    }
    buffer.writeln('theme: ${settings.darkTheme ? 'dark' : 'light'}');
    buffer.writeln('font: ${settings.textPercent}%');
    buffer.writeln('margins: ${settings.overscan}');
    buffer.writeln('homeConfirmed: ${settings.homeConfirmed}');
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final future = _reportFuture;
    return AlertDialog(
      title: Text(t('Диагностика', 'Diagnostics')),
      content: SizedBox(
        width: 620,
        height: 400,
        child: FutureBuilder<String>(
          future: future,
          builder: (context, snapshot) => SingleChildScrollView(
            child: SelectableText(
              snapshot.data ?? t('Сбор данных…', 'Collecting…'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Закрыть', 'Close'))),
        FilledButton(
          onPressed: () async {
            final text = await future;
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(t('Скопировать отчёт', 'Copy report')),
        ),
      ],
    );
  }
}

/// Assign an action to any remote button. Unmapped buttons keep their system
/// behaviour, so vendor Netflix or YouTube keys stay untouched by default.
class RemoteKeysDialog extends StatefulWidget {
  const RemoteKeysDialog({super.key, required this.english});

  final bool english;

  @override
  State<RemoteKeysDialog> createState() => _RemoteKeysDialogState();
}

class _RemoteKeysDialogState extends State<RemoteKeysDialog> {
  static const _actions = <String, (String, String)>{
    'sources': ('Источники', 'TV inputs'),
    'tvapp': ('Штатное ТВ', 'System TV app'),
    'tv': ('Вкладка ТВ', 'TV tab'),
    'apps': ('Вкладка приложений', 'Apps tab'),
    'store': ('Магазин', 'Store tab'),
    'settings': ('Настройки', 'Settings'),
  };

  String? _capturing;
  String? _message;

  String t(String ru, String en) => widget.english ? en : ru;

  bool _listen(KeyEvent event) {
    final action = _capturing;
    if (action == null || event is! KeyDownEvent) return false;
    final code = event.physicalKey.usbHidUsage != 0 ? event.physicalKey.usbHidUsage : event.logicalKey.keyId;
    _capturing = null;
    unawaited(context.read<SettingsService>().setKeyAction(code, action));
    setState(() => _message = '${t('Назначено', 'Assigned')}: ${remoteKeyLabel(code)}');
    return true;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_listen);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_listen);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final map = settings.keyMap;
    return AlertDialog(
      title: Text(t('Кнопки пульта', 'Remote buttons')),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(
                  'Нажмите «Назначить», затем нужную кнопку пульта. Неназначенные кнопки обрабатывает система.',
                  'Press "Assign", then the remote button. Unmapped buttons keep their system behaviour.',
                ),
              ),
              const SizedBox(height: 8),
              for (final entry in _actions.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(child: Text(t(entry.value.$1, entry.value.$2))),
                      Text(
                        map.entries
                            .where((item) => item.value == entry.key)
                            .map((item) => remoteKeyLabel(item.key))
                            .join(', '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(width: 12),
                      TvFocusRegion(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _capturing = entry.key),
                          child: Text(
                            _capturing == entry.key ? t('Нажмите кнопку…', 'Press a button…') : t('Назначить', 'Assign'),
                          ),
                        ),
                      ),
                      if (map.containsValue(entry.key))
                        IconButton(
                          tooltip: t('Сбросить', 'Clear'),
                          onPressed: () {
                            for (final item in map.entries.where((item) => item.value == entry.key).toList()) {
                              unawaited(settings.setKeyAction(item.key, ''));
                            }
                          },
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                ),
              if (_message case final message?) Padding(padding: const EdgeInsets.only(top: 8), child: Text(message)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => unawaited(settings.clearKeyMap()), child: Text(t('Сбросить всё', 'Reset all'))),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Закрыть', 'Close'))),
      ],
    );
  }
}

