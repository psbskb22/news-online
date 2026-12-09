# News Online

A news reader for Android and the web, built with Flutter. It reads the
public RSS and Atom feeds of well-known publishers, so it needs no API key
and no account.

## Features

- **For you**: stories from the topics you pick on first run, taking turns
  between topics and publishers, newest first.
- **Topics**: top stories, world, India, business, technology, science,
  health, sports and entertainment, each with a carousel of top stories
  and a "Latest" list that keeps loading as you scroll.
- **Reader**: a clean reading view with the story's picture, author,
  reading time and adjustable text size. In the app, the whole story is
  read from the publisher's page when the feed only has a summary.
- **Search**: Google News search plus the stories in the app (in the
  browser, the latest stories of every topic), with recent searches.
- **Saved**: save stories for later, read them offline, swipe to remove
  and undo.
- **Offline**: the latest copy of every feed is kept, so the app opens
  with stories and says when it is showing kept ones.
- **Sharing**: the Android share sheet, the browser's share sheet, or a
  copied link where neither exists.
- **Layouts**: a bottom bar on phones, a side rail on tablets, and the
  story beside the list on wide screens.
- **Settings**: a true-black dark theme (the default), light, or as the
  device is set; reader text size, topics, and
  which publishers to show.
- Material 3 design, predictive back on Android, and text, contrast and
  tap-target sizes checked against the accessibility guidelines in tests.

## Sources

BBC News, The New York Times, The Hindu, The Guardian, Firstpost, DW,
The Times of India, News18, NDTV, Al Jazeera, Wired, Fox News, The Verge,
Ars Technica, ScienceDaily and NASA, plus Google News for search.

Browsers only let a page read feeds whose servers allow it (CORS), so the
web build shows The New York Times, Firstpost, DW, News18, Wired, Fox News
and NASA. Settings lists the others as "Only in the app". The web build also
shows the feed's summary rather than the whole story, and searches the
stories it has loaded rather than Google News.

## How it is built

- Flutter 3.50 with the `material_ui` package.
- State in signals (`just_signals`), services found through `just_di`,
  and settings, saved stories and kept feeds in `just_storage`.
- Feeds are read with `http` and `xml`; story pages with `html`. Parsing
  runs in a background isolate in the app.
- Sharing and opening links use the app's own code: a method channel to
  Kotlin on Android, and the Web Share API in browsers.

```
lib/
  main.dart
  app/
    app.dart, di.dart, theme.dart
    news/      feeds, parsing, sources, caching, full-text extraction
    state/     feeds, search, saved stories, settings
    platform/  share and open links (Android, desktop, web)
    ui/        screens and widgets
tool/
  generate_icons.dart  draws every platform's app icon
```

## App icon

The icon, a front page with a folded corner on the brand's red-orange, is
drawn in code (`lib/app/ui/widgets/logo.dart`), and the app's header uses
the same drawing. After changing it, redraw the icons for Android
(including the adaptive and themed icons), the web, iOS, macOS and
Windows:

```
flutter test tool/generate_icons.dart
```

## Running

```
flutter pub get
flutter run                      # a connected Android device or emulator
flutter run -d chrome            # the web build
flutter build apk --release
flutter build web --release
```

## Tests

```
flutter analyze
flutter test
```

The tests cover feed parsing (RSS 2.0, RSS 1.0, Atom, Google News),
dates and text clean-up, full-text extraction, the feed, search, saved
and settings state, and the main screens: first run, topics, pull to
refresh, infinite scroll, reading and saving, offline use, search,
sharing, settings, the wide layout, the web build and accessibility.
