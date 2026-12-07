import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:html/parser.dart' as html;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'brand.dart';
import 'languages/localization.dart';
import 'reading_theme.dart';

void registerReferenceLicenses() {
  const notices = {
    'Reference archives · DevDocs': 'NOTICE.md',
    'Git': 'Git-COPYING.txt',
    'Bash': 'Bash-GFDL.html',
    'PowerShell documentation': 'PowerShell-LICENSE.md',
    'PowerShell examples': 'PowerShell-LICENSE-CODE.md',
    'PowerShell third-party notices': 'PowerShell-ThirdPartyNotices.md',
  };
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: name, value: filename) in notices.entries) {
      final source = await rootBundle.loadString('assets/offline/$filename');
      final license = filename.endsWith('.html')
          ? (html.parse(source).body?.text ?? source)
          : source;
      yield LicenseEntryWithLineBreaks([name], license.trim());
    }
  });
}

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, required this.palette});

  final ReadingColors palette;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final _package = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('About'))),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<PackageInfo>(
            future: _package,
            builder: (context, snapshot) {
              final package = snapshot.data;
              final version = package == null
                  ? null
                  : context.tr('Version {version} · build {build}', {
                      'version': package.version,
                      'build': package.buildNumber,
                    });
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          BrandMark(palette: widget.palette, size: 64),
                          const SizedBox(height: 12),
                          Text(
                            context.displayName,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr('Developed by Dixon Studio'),
                            textAlign: TextAlign.center,
                          ),
                          if (version != null || snapshot.hasError) ...[
                            const SizedBox(height: 4),
                            Text(
                              version ??
                                  context.tr('Version information unavailable'),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Rights holder of original material'),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          const Text('Дмитрий Муравьёв'),
                          const SizedBox(height: 12),
                          Text(
                            context.tr(
                              'Third-party materials follow their own license terms.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: Text(context.tr('Third-party licenses')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: context.displayName,
                        applicationVersion: version,
                        applicationIcon: BrandMark(palette: widget.palette),
                        applicationLegalese: context.tr(
                          'Developed by Dixon Studio',
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
