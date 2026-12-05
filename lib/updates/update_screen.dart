import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../downloads.dart';
import '../github_project.dart';
import '../native_docs.dart';
import 'native_install.dart';
import 'update_service.dart';

class UpdateScreen extends StatefulWidget {
  const UpdateScreen({
    super.key,
    required this.libraryIdle,
    this.service = const UpdateService(),
    this.device = UpdateDevice.current,
  });

  final bool Function() libraryIdle;
  final UpdateService service;
  final Future<UpdateDevice> Function() device;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

enum _UpdateOperation { check, download, install }

class _UpdateScreenState extends State<UpdateScreen> {
  late final _device = widget.device();
  AppUpdate? _update;
  File? _file;
  _UpdateOperation? _operation;
  String? _status;
  double? _progress;
  bool _permission = false;

  Future<void> _run(
    _UpdateOperation operation,
    Future<void> Function() work,
  ) async {
    if (_operation != null) return;
    setState(() {
      _operation = operation;
      _progress = null;
      _status = null;
    });
    try {
      await work();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error is DownloadError
            ? error.message
            : switch (operation) {
                _UpdateOperation.check =>
                  'Не удалось проверить релизы. Проверь подключение к GitHub.',
                _UpdateOperation.download => 'Не удалось скачать обновление. Проверь подключение и свободное место.',
                _UpdateOperation.install =>
                  'Не удалось открыть системный установщик.',
              };
      });
    } finally {
      if (mounted) setState(() => _operation = null);
    }
  }

  Future<void> _check() => _run(_UpdateOperation.check, () async {
    final update = await widget.service.check(await _device);
    if (!mounted) return;
    setState(() {
      _update = update;
      _file = null;
      _permission = false;
      if (update == null) {
        _status = 'Для этого устройства нет более новой сборки.';
      }
    });
  });

  Future<void> _download(AppUpdate update) async {
    final confirmed = await _confirm(
      'Скачать версию ${update.version}?',
      switch (update.bytes) {
        final int bytes => 'Размер файла ${megabytes(bytes)}.',
        null => 'Размер файла появится при скачивании.',
      },
      'Скачать',
    );
    if (!confirmed || !mounted) return;
    await _run(_UpdateOperation.download, () async {
      final file = await widget.service.download(
        update,
        progress: (received, total) {
          if (mounted) {
            setState(() => _progress = total == null ? null : received / total);
          }
        },
      );
      if (mounted) setState(() => _file = file);
    });
    if (mounted && _file != null) await _install();
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Позже'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _install() async {
    final file = _file;
    if (file == null || _operation != null) return;
    final approved = await _confirm(
      'Установить версию ${_update!.version}?',
      Platform.isWindows
          ? 'Приложение закроется и откроется окно установки Windows.'
          : 'Для завершения подтверди установку в Android.',
      'Установить',
    );
    if (!approved || !mounted) return;
    if (!widget.libraryIdle()) {
      setState(
        () => _status = 'Дождись завершения операции с офлайн-библиотекой.',
      );
      return;
    }
    await _run(_UpdateOperation.install, () async {
      final result = await requestInstallation(file);
      if (!mounted) return;
      setState(() {
        _permission = result == InstallRequest.permissionRequired;
        _status = _permission
            ? 'Android просит разрешить установку из этого приложения. Вернись сюда после разрешения и нажми «Установить».'
            : 'Системный установщик открыт.';
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = _update;
    final idle = _operation == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Обновления')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                FutureBuilder(
                  future: _device,
                  builder: (context, snapshot) => Text(
                    snapshot.data == null
                        ? 'Кот под рукой'
                        : 'Установлена версия ${snapshot.data!.version}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Проверка выполняется по выпускам в репозитории GitHub.',
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    onPressed: idle ? _check : null,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Проверить обновления'),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => openDocumentation(githubReleases),
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: const Text('Открыть выпуски на GitHub'),
                  ),
                ),
                if (!idle) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: _progress),
                ],
                if (_status case final String status)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(status),
                  ),
                if (current != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Версия ${current.version}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (current.prerelease)
                            const Text('Предварительный выпуск'),
                          if (current.bytes case final int bytes)
                            Text(megabytes(bytes)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (_permission)
                                OutlinedButton(
                                  onPressed: idle
                                      ? () => _run(
                                          _UpdateOperation.install,
                                          openInstallPermission,
                                        )
                                      : null,
                                  child: const Text('Разрешение Android'),
                                ),
                              FilledButton(
                                onPressed: !idle
                                    ? null
                                    : _file == null
                                    ? () => _download(current)
                                    : _install,
                                child: Text(
                                  _file == null ? 'Скачать' : 'Установить',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
