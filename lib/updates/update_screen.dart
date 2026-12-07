import '../languages/localization.dart';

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
  static const _permissionInstructions =
      'Android requires permission to install from this app. Grant permission, then return and tap Install.';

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
        _status = error is HttpDownloadError
            ? context.tr(error.message, {'status': error.statusCode})
            : error is DownloadError
            ? context.tr(error.message)
            : switch (operation) {
                _UpdateOperation.check => context.tr(
                  'Could not check releases. Check the GitHub connection.',
                ),
                _UpdateOperation.download => context.tr(
                  'Could not download the update. Check the connection and free space.',
                ),
                _UpdateOperation.install => context.tr(
                  'Could not open the system installer.',
                ),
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
        _status = context.tr('No newer build is available for this device.');
      }
    });
  });

  Future<void> _download(AppUpdate update) async {
    final confirmed = await _confirm(
      context.tr('Download version {version}?', {'version': update.version}),
      switch (update.bytes) {
        final int bytes => context.tr('Download size {size}.', {
          'size': megabytes(bytes),
        }),
        null => context.tr('The size will appear when the download starts.'),
      },
      context.tr('Download'),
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
              child: Text(context.tr('Later')),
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
      context.tr('Install version {version}?', {'version': _update!.version}),
      Platform.isWindows
          ? context.tr('The app will close and Windows Installer will open.')
          : context.tr('Confirm installation in Android to finish.'),
      context.tr('Install'),
    );
    if (!approved || !mounted) return;
    if (!widget.libraryIdle()) {
      setState(
        () => _status = context.tr(
          'Wait for the offline library operation to finish.',
        ),
      );
      return;
    }
    await _run(_UpdateOperation.install, () async {
      final result = await requestInstallation(file);
      if (!mounted) return;
      setState(() {
        _permission = result == InstallRequest.permissionRequired;
        _status = _permission
            ? null
            : context.tr('The system installer is open.');
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = _update;
    final idle = _operation == null;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Updates'))),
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
                        ? context.displayName
                        : context.tr('Installed version {version}', {
                            'version': snapshot.data!.version,
                          }),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Text(context.tr('Checks published versions on GitHub.')),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    onPressed: idle ? _check : null,
                    icon: const Icon(Icons.refresh),
                    label: Text(context.tr('Check for updates')),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => openDocumentation(githubReleases),
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: Text(context.tr('Open GitHub releases')),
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
                            context.tr('Version {version}', {
                              'version': current.version,
                            }),
                            style: theme.textTheme.titleMedium,
                          ),
                          if (current.prerelease)
                            Text(context.tr('Pre-release')),
                          if (current.bytes case final int bytes)
                            Text(megabytes(bytes)),
                          const SizedBox(height: 8),
                          if (_permission) ...[
                            OutlinedButton(
                              onPressed: idle
                                  ? () => _run(
                                      _UpdateOperation.install,
                                      openInstallPermission,
                                    )
                                  : null,
                              child: Text(context.tr('Android permission')),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '(${context.tr(_permissionInstructions)})',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          FilledButton(
                            onPressed: !idle
                                ? null
                                : _file == null
                                ? () => _download(current)
                                : _install,
                            child: Text(
                              _file == null
                                  ? context.tr('Download')
                                  : context.tr('Install'),
                            ),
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
