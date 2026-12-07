import 'package:material_ui/material_ui.dart';

import 'about_screen.dart';
import 'profile.dart';
import 'languages/language_screen.dart';
import 'languages/localization.dart';
import 'languages/packs.dart';
import 'reading_theme.dart';
import 'search_layout.dart';
import 'updates/update_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.profile,
    required this.openLibrary,
    required this.libraryIdle,
    this.languages,
  });

  final ProfileController profile;
  final VoidCallback openLibrary;
  final bool Function() libraryIdle;
  final LanguagePacks? languages;

  Future<void> _save(BuildContext context, Future<void> change) async {
    try {
      await change;
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('Could not save the appearance settings')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: profile,
    builder: (context, value, child) => Scaffold(
      appBar: AppBar(title: Text(context.tr('Settings'))),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Appearance'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          context.tr('Theme'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final theme in ReadingTheme.values)
                              ChoiceChip(
                                avatar: Icon(theme.icon, size: 18),
                                label: Text(context.tr(theme.label)),
                                selected: value.theme == theme,
                                onSelected: (selected) {
                                  if (selected) {
                                    _save(context, profile.changeTheme(theme));
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.tr('Accent color'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final accent in ReadingAccent.values)
                              ChoiceChip(
                                avatar: CircleAvatar(
                                  backgroundColor: accent.swatch,
                                ),
                                label: Text(context.tr(accent.label)),
                                selected: value.accent == accent,
                                onSelected: (selected) {
                                  if (selected) {
                                    _save(
                                      context,
                                      profile.changeAccent(accent),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.tr('Visual style'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final style in ReadingStyle.values)
                              ChoiceChip(
                                avatar: Icon(style.icon, size: 18),
                                label: Text(context.tr(style.label)),
                                selected: value.style == style,
                                onSelected: (selected) {
                                  if (selected) {
                                    _save(context, profile.changeStyle(style));
                                  }
                                },
                              ),
                          ],
                        ),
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
                          context.tr('Search layout'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final layout in SearchLayout.values)
                              ChoiceChip(
                                avatar: Icon(layout.icon, size: 18),
                                label: Text(context.tr(layout.label)),
                                selected: value.searchLayout == layout,
                                onSelected: (selected) {
                                  if (selected) {
                                    _save(
                                      context,
                                      profile.changeSearchLayout(layout),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (languages case final LanguagePacks installed) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.translate),
                      title: Text(context.tr('Languages')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => LanguageScreen(
                            packs: installed,
                            profile: profile,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.library_books_outlined),
                    title: Text(context.tr('Offline libraries')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: openLibrary,
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.system_update_alt_outlined),
                    title: Text(context.tr('Check for updates')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            UpdateScreen(libraryIdle: libraryIdle),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(context.tr('About')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => AboutScreen(
                          palette: ReadingColors.of(value.theme, value.accent),
                        ),
                      ),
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
