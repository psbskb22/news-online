import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/news_repository.dart';
import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/state/settings.dart';
import 'package:news_online/app/ui/topic_icons.dart';
import 'package:news_online/app/ui/widgets/messages.dart';

/// Theme, reader text size, followed topics, sources, and storage.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = JustDi.get<AppSettings>();
    final repository = JustDi.get<NewsRepository>();
    final theme = Theme.of(context);
    final available = repository.availableSources;
    final appOnly = [
      for (final source in repository.sources)
        if (!available.contains(source)) source,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              const SectionTitle('Appearance'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SignalBuilder<ThemeMode>(
                  signal: settings.themeMode,
                  builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined),
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (modes) =>
                        unawaited(settings.setThemeMode(modes.single)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SignalBuilder<double>(
                signal: settings.readerScale,
                builder: (context, scale, _) => ListTile(
                  title: const Text('Reader text size'),
                  subtitle: Slider(
                    value: scale,
                    min: minReaderScale,
                    max: maxReaderScale,
                    divisions: 15,
                    label: '${(scale * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        '${(value * 100).round()} percent',
                    onChanged: (value) =>
                        unawaited(settings.setReaderScale(value)),
                  ),
                  trailing: Text('${(scale * 100).round()}%'),
                ),
              ),
              const SectionTitle('Your topics'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'These make up “For you”, and come first on the home screen.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SignalBuilder<List<Topic>>(
                  signal: settings.followedTopics,
                  builder: (context, followed, _) => TopicChips(
                    followed: followed,
                    onToggle: settings.toggleTopic,
                  ),
                ),
              ),
              const SectionTitle('Sources'),
              SignalBuilder<Set<String>>(
                signal: settings.hiddenSources,
                builder: (context, hidden, _) => Column(
                  children: [
                    for (final source in available)
                      SwitchListTile(
                        secondary: _SourceAvatar(source: source),
                        title: Text(source.name),
                        subtitle: Text(
                          source.feeds.keys.map((t) => t.label).join(', '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        value: !hidden.contains(source.id),
                        onChanged: (shown) => unawaited(
                          settings.setSourceShown(source.id, shown: shown),
                        ),
                      ),
                  ],
                ),
              ),
              if (appOnly.isNotEmpty) ...[
                const NoticeBanner(
                  icon: Icons.phone_android,
                  text:
                      'These sources are in the Android app. Their sites '
                      "don't let web pages read their feeds, so the web "
                      "version can't show them.",
                ),
                for (final source in appOnly)
                  ListTile(
                    enabled: false,
                    leading: _SourceAvatar(source: source),
                    title: Text(source.name),
                    subtitle: const Text('Only in the app'),
                  ),
              ],
              const SectionTitle('Storage'),
              ListTile(
                leading: const Icon(Icons.cleaning_services_outlined),
                title: const Text('Clear stories kept for offline'),
                subtitle: const Text('Saved stories stay.'),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await repository.cache.clear();
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Offline stories cleared')),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.history_toggle_off),
                title: const Text('Clear reading history'),
                subtitle: const Text(
                  'Stories you opened show as unread again.',
                ),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await JustDi.get<ReadHistory>().clear();
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Reading history cleared')),
                  );
                },
              ),
              const SectionTitle('About'),
              ListTile(
                leading: const Icon(Icons.newspaper),
                title: const Text('News Online 2.0'),
                subtitle: const Text(
                  'Stories come from the publishers’ free public RSS feeds. '
                  'Every story links to the publisher’s own site.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A chip for every topic; the followed ones are selected.
class TopicChips extends StatelessWidget {
  const TopicChips({super.key, required this.followed, required this.onToggle});

  final List<Topic> followed;
  final Future<void> Function(Topic topic) onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final topic in Topic.values)
          FilterChip(
            avatar: Icon(topicIcon(topic), size: 18),
            label: Text(topic.label),
            selected: followed.contains(topic),
            // At least one topic stays followed.
            onSelected: followed.length == 1 && followed.contains(topic)
                ? null
                : (_) => unawaited(onToggle(topic)),
          ),
      ],
    );
  }
}

class _SourceAvatar extends StatelessWidget {
  const _SourceAvatar({required this.source});

  final NewsSource source;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 16,
        backgroundColor: Color(source.color),
        child: Text(
          source.name.characters.first,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
