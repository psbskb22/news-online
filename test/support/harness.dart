import 'package:flutter_test/flutter_test.dart';
import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/app.dart';
import 'package:news_online/app/di.dart';
import 'package:news_online/app/state/settings.dart';

import 'fakes.dart';

const phone = Size(390, 844);
const desktop = Size(1400, 900);

/// Starts News Online over the test network and storage, at [size], and
/// waits for it to settle. Animations are turned off, as a device asking
/// for less motion would.
Future<FakeLinkActions> startApp(
  WidgetTester tester, {
  required FakeNews network,
  MemoryStorage? storage,
  bool onboarded = true,
  bool onWeb = false,
  Size size = phone,
}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  addTearDown(tester.view.reset);

  final kept = storage ?? MemoryStorage();
  if (onboarded) kept.values[AppSettings.onboardedKey] = 'true';
  final links = FakeLinkActions();
  await startServices(
    storage: kept,
    httpClient: network.client,
    links: links,
    sources: testSources,
    onWeb: onWeb,
    useIsolates: false,
  );
  addTearDown(JustDi.reset);
  await tester.pumpWidget(const NewsOnlineApp());
  await tester.pumpAndSettle();
  return links;
}

/// Taps the navigation destination labelled [label].
Future<void> goTo(WidgetTester tester, String label) async {
  final bar = find.byType(NavigationBar);
  final destinations = bar.evaluate().isNotEmpty
      ? bar
      : find.byType(NavigationRail);
  await tester.tap(
    find.descendant(of: destinations, matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}
