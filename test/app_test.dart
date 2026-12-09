import 'package:flutter_test/flutter_test.dart';
import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/platform/link_actions.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/state/settings.dart';
import 'package:news_online/app/ui/reader_page.dart';
import 'package:news_online/app/ui/widgets/logo.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

/// The list of stories on screen (chips scroll sideways; this one down).
final storyList = find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

void main() {
  late FakeNews network;

  setUp(() => network = FakeNews());

  testWidgets('first run: the picked topics make up For you', (tester) async {
    await startApp(tester, network: network, onboarded: false);
    expect(find.text('Welcome to News Online'), findsOneWidget);
    expect(find.byType(NewsOnlineLogo), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Sports'));
    await tester.tap(find.widgetWithText(FilterChip, 'World'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show my news'));
    await tester.pumpAndSettle();

    final settings = JustDi.get<AppSettings>();
    expect(settings.onboarded.value, isTrue);
    expect(settings.followedTopics.value, [
      Topic.top,
      Topic.india,
      Topic.technology,
      Topic.sports,
    ]);
    expect(find.widgetWithText(ChoiceChip, 'For you'), findsOneWidget);
    expect(find.text('Alpha News Top stories story 1'), findsOneWidget);
  });

  testWidgets('home: latest stories, topics and pull to refresh', (
    tester,
  ) async {
    await startApp(tester, network: network);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Alpha News Top stories story 1'), findsOneWidget);
    // The app's logo heads the home screen.
    expect(find.byType(NewsOnlineLogo), findsOneWidget);

    final world = find.widgetWithText(ChoiceChip, 'World');
    await tester.ensureVisible(world);
    await tester.pumpAndSettle();
    await tester.tap(world);
    await tester.pumpAndSettle();
    // The picked chip comes to the middle of the row.
    expect(
      tester.getCenter(world).dx,
      moreOrLessEquals(phone.width / 2, epsilon: 1),
    );
    expect(find.text('Alpha News World story 1'), findsOneWidget);
    expect(find.text('Alpha News Top stories story 1'), findsNothing);

    final before = network.requests.length;
    await tester.fling(find.text('Latest'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(network.requests.length, greaterThan(before));
  });

  testWidgets('more stories load near the end (infinite scroll)', (
    tester,
  ) async {
    await startApp(tester, network: network);
    // The first feeds: top stories, world and India.
    expect(
      network.requests.map((u) => u.toString()),
      contains('https://beta.example/india.xml'),
    );
    await tester.scrollUntilVisible(
      find.text("You're all caught up"),
      600,
      scrollable: storyList,
    );
    // Then the rest of For you's feeds, as the end came near.
    expect(
      network.requests.map((u) => u.toString()),
      containsAll([
        'https://beta.example/technology.xml',
        'https://beta.example/top.xml',
        'https://alpha.example/technology.xml',
      ]),
    );
  });

  testWidgets('reading a story, saving it, and reading it offline', (
    tester,
  ) async {
    await startApp(tester, network: network);
    await tester.tap(find.text('Alpha News Top stories story 1'));
    await tester.pumpAndSettle();

    // The whole story, from its page.
    expect(find.byType(ReaderView), findsOneWidget);
    expect(
      find.textContaining('Paragraph 3 of the whole story'),
      findsOneWidget,
    );
    expect(find.text('Read on Alpha News'), findsOneWidget);

    await tester.tap(find.byTooltip('Save for later'));
    await tester.pumpAndSettle();
    expect(find.text('Saved for later'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await goTo(tester, 'Saved');
    expect(find.text('1 saved · 1 readable offline'), findsOneWidget);
    expect(find.text('Available offline'), findsOneWidget);

    network.offline = true;
    await tester.tap(find.text('Alpha News Top stories story 1').hitTestable());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Paragraph 5 of the whole story'),
      findsOneWidget,
    );
  });

  testWidgets('a saved story can be swiped away and brought back', (
    tester,
  ) async {
    await startApp(tester, network: network);
    await tester.tap(find.byTooltip('Save for later').first);
    await tester.pumpAndSettle();
    await goTo(tester, 'Saved');
    final tile = find.text('Alpha News Top stories story 1').hitTestable();
    await tester.drag(tile, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved yet'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(JustDi.get<Bookmarks>().saved.value, hasLength(1));
  });

  testWidgets('offline with nothing kept: a message and a way to retry', (
    tester,
  ) async {
    network.offline = true;
    await startApp(tester, network: network);
    expect(find.text("You're offline"), findsOneWidget);

    network.offline = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha News Top stories story 1'), findsOneWidget);
  });

  testWidgets('kept stories show offline, with a notice', (tester) async {
    final storage = MemoryStorage();
    await startApp(tester, network: network, storage: storage);
    await tester.pumpWidget(const SizedBox());
    JustDi.reset();

    network.offline = true;
    await startApp(tester, network: network, storage: storage);
    expect(
      find.textContaining("You're offline. Showing stories"),
      findsOneWidget,
    );
    expect(find.text('Alpha News Top stories story 1'), findsOneWidget);
  });

  testWidgets('search finds stories in the app and online', (tester) async {
    await startApp(tester, network: network);
    await goTo(tester, 'Search');
    expect(find.text('Try'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'top stories story 2');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Alpha News Top stories story 2'), findsOneWidget);
    expect(
      find.text('Online result about top stories story 2'),
      findsOneWidget,
    );
    expect(find.text('Gamma Post'), findsOneWidget);
    expect(find.text('3 stories'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);
    expect(
      find.widgetWithText(ListTile, 'top stories story 2'),
      findsOneWidget,
    );
  });

  testWidgets('sharing copies the link where there is no share sheet', (
    tester,
  ) async {
    final links = await startApp(tester, network: network);
    links.shareResult = ShareResult.copied;
    await tester.tap(find.byTooltip('Share').first);
    await tester.pumpAndSettle();
    expect(links.shared, ['https://alpha.example/top/story-1']);
    expect(find.text('Link copied'), findsOneWidget);
  });

  testWidgets('settings: dark on black by default, light on request', (
    tester,
  ) async {
    await startApp(tester, network: network);
    ThemeMode mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(mode(), ThemeMode.dark);
    final home = tester.element(find.text('Latest'));
    expect(Theme.of(home).scaffoldBackgroundColor, const Color(0xFF000000));

    await goTo(tester, 'Settings');
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(mode(), ThemeMode.light);
  });

  testWidgets('settings: hiding a source', (tester) async {
    await startApp(tester, network: network);
    await goTo(tester, 'Settings');

    await tester.tap(find.widgetWithText(SwitchListTile, 'Alpha News'));
    await tester.pumpAndSettle();
    await goTo(tester, 'Home');
    expect(find.text('Alpha News Top stories story 1'), findsNothing);
    expect(find.text('Beta Times Top stories story 1'), findsOneWidget);
  });

  testWidgets('wide screens open stories beside the list', (tester) async {
    await startApp(tester, network: network, size: desktop);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Pick a story'), findsOneWidget);

    await tester.tap(find.text('Alpha News Top stories story 1'));
    await tester.pumpAndSettle();
    expect(find.text('Pick a story'), findsNothing);
    expect(find.byType(ReaderView), findsOneWidget);
    // Still on the home screen: no page was pushed.
    expect(find.text('Latest'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Pick a story'), findsOneWidget);
  });

  testWidgets('the web build says which sources are app-only', (tester) async {
    await startApp(tester, network: network, onWeb: true);
    expect(find.text('Beta Times Top stories story 1'), findsNothing);
    await goTo(tester, 'Settings');
    await tester.scrollUntilVisible(
      find.text('Only in the app'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Only in the app'), findsOneWidget);
  });

  testWidgets('home meets the accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await startApp(tester, network: network);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    // The light theme reads as clearly as the black one.
    await JustDi.get<AppSettings>().setThemeMode(ThemeMode.light);
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    // Each story reads as one item: headline, source and time.
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Alpha News Top stories story 1, Alpha News'),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });
}
