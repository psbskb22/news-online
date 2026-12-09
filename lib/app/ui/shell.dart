import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/ui/article_actions.dart';
import 'package:news_online/app/ui/home_page.dart';
import 'package:news_online/app/ui/reader_page.dart';
import 'package:news_online/app/ui/saved_page.dart';
import 'package:news_online/app/ui/search_page.dart';
import 'package:news_online/app/ui/settings_page.dart';

/// Below this width, a bottom navigation bar; above it, a side rail.
const railBreakpoint = 640.0;

/// From this width, stories open in a pane beside the list.
const paneBreakpoint = 1100.0;

/// The app's frame: Home, Search, Saved and Settings, with a bottom bar on
/// phones, a rail on tablets, and a reader pane beside the list on wide
/// screens.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _settingsIndex = 3;
  var _index = 0;

  void _select(int index) => setState(() => _index = index);

  List<_Destination> get _destinations => const [
    _Destination('Home', Icons.home_outlined, Icons.home),
    _Destination('Search', Icons.search, Icons.saved_search),
    _Destination('Saved', Icons.bookmarks_outlined, Icons.bookmarks),
    _Destination('Settings', Icons.settings_outlined, Icons.settings),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final pages = IndexedStack(
      index: _index,
      children: [
        HomePage(onOpenSettings: () => _select(_settingsIndex)),
        const SearchPage(),
        const SavedPage(),
        const SettingsPage(),
      ],
    );
    if (width < railBreakpoint) {
      return ReaderPaneScope(
        active: false,
        child: Scaffold(
          body: pages,
          // A hairline keeps the bar apart from the page on black.
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: Theme.of(context).brightness == Brightness.dark
                    ? BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                        width: 0.5,
                      )
                    : BorderSide.none,
              ),
            ),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                for (final destination in _destinations)
                  NavigationDestination(
                    icon: _icon(destination, selected: false),
                    selectedIcon: _icon(destination, selected: true),
                    label: destination.label,
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final withPane = width >= paneBreakpoint && _index != _settingsIndex;
    return ReaderPaneScope(
      active: withPane,
      child: Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                groupAlignment: -0.85,
                destinations: [
                  for (final destination in _destinations)
                    NavigationRailDestination(
                      icon: _icon(destination, selected: false),
                      selectedIcon: _icon(destination, selected: true),
                      label: Text(destination.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              if (withPane) ...[
                SizedBox(width: 500, child: pages),
                const VerticalDivider(width: 1),
                const Expanded(child: ReaderPane()),
              ] else
                Expanded(child: pages),
            ],
          ),
        ),
      ),
    );
  }

  /// The Saved icon carries the number of saved stories.
  Widget _icon(_Destination destination, {required bool selected}) {
    final icon = Icon(selected ? destination.selectedIcon : destination.icon);
    if (destination.label != 'Saved') return icon;
    return SignalBuilder<List<SavedArticle>>(
      signal: JustDi.get<Bookmarks>().saved,
      builder: (context, saved, _) => Badge(
        isLabelVisible: saved.isNotEmpty,
        label: Text('${saved.length}'),
        child: icon,
      ),
    );
  }
}

final class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
