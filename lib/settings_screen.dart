import 'package:material_ui/material_ui.dart';

import 'profile.dart';
import 'reading_theme.dart';
import 'search_layout.dart';
import 'updates/update_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.profile,
    required this.openLibrary,
    required this.libraryIdle,
  });

  final ProfileController profile;
  final VoidCallback openLibrary;
  final bool Function() libraryIdle;

  Future<void> _save(BuildContext context, Future<void> change) async {
    try {
      await change;
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить оформление')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: profile,
    builder: (context, value, child) => Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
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
                          'Оформление',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Тема',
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
                                label: Text(theme.label),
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
                          'Цвет оформления',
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
                                label: Text(accent.label),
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
                          'Раскладка поиска',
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
                                label: Text(layout.label),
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
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.library_books_outlined),
                    title: const Text('Офлайн-библиотеки'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: openLibrary,
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.system_update_alt_outlined),
                    title: const Text('Проверить обновления'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            UpdateScreen(libraryIdle: libraryIdle),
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
