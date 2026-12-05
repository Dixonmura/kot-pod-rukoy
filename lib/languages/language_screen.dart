import 'package:material_ui/material_ui.dart';

import '../profile.dart';
import 'localization.dart';
import 'packs.dart';

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key, required this.packs, required this.profile});

  final LanguagePacks packs;
  final ProfileController profile;

  Future<void> _perform(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Could not change the language pack. Try again.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirm(
    BuildContext context,
    AppLanguage language, {
    required bool removing,
  }) async {
    final choice = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          removing
              ? context.tr('Remove {language}?', {
                  'language': language.nativeName,
                })
              : context.tr('Download {language}?', {
                  'language': language.nativeName,
                }),
        ),
        content: Text(
          removing
              ? context.tr(
                  'If this language is active, the app will switch that setting to English.',
                )
              : context.tr(
                  'About {size} KiB for the interface and method cards.',
                  {'size': language.estimatedKiB},
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr(removing ? 'Remove' : 'Download')),
          ),
        ],
      ),
    );
    if (choice != true || !context.mounted) return;
    await _perform(context, () async {
      if (removing) {
        await profile.useEnglishIfActive(language);
        await packs.remove(language);
      } else {
        await packs.download(language);
      }
    });
  }

  Widget _selector(
    BuildContext context, {
    required String label,
    required AppLanguage selected,
    required Future<void> Function(AppLanguage) save,
    required String id,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: context.tr(label),
        border: const OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<AppLanguage>(
          key: ValueKey(id),
          isDense: true,
          isExpanded: true,
          value: packs.effective(selected),
          onChanged: packs.busy == null
              ? (value) {
                  if (value != null) _perform(context, () => save(value));
                }
              : null,
          items: [
            for (final language in packs.available)
              DropdownMenuItem(
                value: language,
                child: Text(language.nativeName),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([packs, profile]),
    builder: (context, child) => Scaffold(
      appBar: AppBar(title: Text(context.tr('Languages'))),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _selector(
                  context,
                  label: 'Interface language',
                  selected: profile.value.interfaceLanguage,
                  save: profile.changeInterfaceLanguage,
                  id: 'interface-language',
                ),
                _selector(
                  context,
                  label: 'Documentation language',
                  selected: profile.value.documentationLanguage,
                  save: profile.changeDocumentationLanguage,
                  id: 'documentation-language',
                ),
                const SizedBox(height: 4),
                ListTile(
                  title: Text(AppLanguage.en.nativeName),
                  subtitle: Text(context.tr('Built in')),
                ),
                for (final language in AppLanguage.values.skip(1))
                  Card(
                    child: ListTile(
                      title: Text(language.nativeName),
                      subtitle: Text(switch (packs[language]) {
                        final LanguagePack pack => context.tr(
                          'Installed · {size} KiB',
                          {'size': (pack.bytes / 1024).ceil()},
                        ),
                        null => context.tr('About {size} KiB', {
                          'size': language.estimatedKiB,
                        }),
                      }),
                      trailing: packs.busy == language
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              key: ValueKey('language-${language.name}'),
                              tooltip: context.tr(
                                packs[language] == null ? 'Download' : 'Remove',
                              ),
                              icon: Icon(
                                packs[language] == null
                                    ? Icons.download_outlined
                                    : Icons.delete_outline,
                              ),
                              onPressed: packs.busy == null
                                  ? () => _confirm(
                                      context,
                                      language,
                                      removing: packs[language] != null,
                                    )
                                  : null,
                            ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
