import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/state/search_store.dart';
import 'package:news_online/app/ui/widgets/article_tiles.dart';
import 'package:news_online/app/ui/widgets/messages.dart';

/// Search: a box, recent searches while it's empty, results as you type.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _store = JustDi.get<SearchStore>();
  late final _field = TextEditingController(text: _store.state.peek().query);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _searchFor(String query) {
    _field.text = query;
    unawaited(_store.search(query));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SearchBar(
              controller: _field,
              hintText: 'Search news',
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(
                scheme.surfaceContainerHigh,
              ),
              leading: const Icon(Icons.search),
              trailing: [
                ListenableBuilder(
                  listenable: _field,
                  builder: (context, _) => _field.text.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _field.clear();
                            _store.clear();
                          },
                        ),
                ),
              ],
              textInputAction: TextInputAction.search,
              onChanged: _store.schedule,
              onSubmitted: (query) => unawaited(_store.search(query)),
            ),
          ),
        ),
      ),
      body: SignalBuilder<SearchState>(
        signal: _store.state,
        builder: (context, state, _) => switch (state.status) {
          SearchStatus.idle => _Recent(onPick: _searchFor),
          _
              when state.results.isEmpty &&
                  state.status == SearchStatus.searching =>
            const Center(child: CircularProgressIndicator()),
          _ when state.results.isEmpty => MessageView(
            icon: Icons.search_off,
            title: 'No stories found',
            message: _store.searchesOnline
                ? state.onlineFailure == FetchFailure.network
                      ? "You're offline, and no stories in the app match “${state.query}”."
                      : 'Nothing matches “${state.query}”. Try other words.'
                : 'None of the latest stories match “${state.query}”. Try other words.',
          ),
          _ => _Results(state: state, online: _store.searchesOnline),
        },
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state, required this.online});

  final SearchState state;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final count = state.results.length;
    final note = switch ((online, state.onlineFailure)) {
      (false, _) => 'Searched the latest stories from every topic.',
      (true, null) => null,
      (true, _) => "Couldn't reach Google News; showing stories in the app.",
    };
    return CustomScrollView(
      slivers: [
        if (state.status == SearchStatus.searching)
          const SliverToBoxAdapter(child: LinearProgressIndicator()),
        if (note != null)
          SliverToBoxAdapter(
            child: NoticeBanner(icon: Icons.info_outline, text: note),
          ),
        SliverToBoxAdapter(
          child: Semantics(
            liveRegion: true,
            child: SectionTitle('$count ${count == 1 ? 'story' : 'stories'}'),
          ),
        ),
        SliverList.separated(
          itemCount: count,
          itemBuilder: (context, index) =>
              ArticleTile(article: state.results[index], showSummary: true),
          separatorBuilder: (context, index) =>
              const Divider(height: 1, indent: 16, endIndent: 16),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.onPick});

  final ValueChanged<String> onPick;

  static const _ideas = [
    'Climate',
    'Cricket',
    'Artificial intelligence',
    'Elections',
    'Space',
    'Markets',
  ];

  @override
  Widget build(BuildContext context) {
    final store = JustDi.get<SearchStore>();
    return SignalBuilder<List<String>>(
      signal: store.recent,
      builder: (context, recent, _) => ListView(
        children: [
          if (recent.isNotEmpty) ...[
            const SectionTitle('Recent searches'),
            for (final query in recent)
              ListTile(
                leading: const Icon(Icons.history),
                title: Text(query),
                onTap: () => onPick(query),
                trailing: IconButton(
                  tooltip: 'Forget “$query”',
                  icon: const Icon(Icons.close),
                  onPressed: () => unawaited(store.forget(query)),
                ),
              ),
          ],
          const SectionTitle('Try'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final idea in _ideas)
                  ActionChip(
                    avatar: const Icon(Icons.trending_up, size: 18),
                    label: Text(idea),
                    onPressed: () => onPick(idea),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              store.searchesOnline
                  ? 'Search looks through Google News and the stories in the app.'
                  : 'Search looks through the latest stories from every topic.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
