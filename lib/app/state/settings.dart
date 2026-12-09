import 'dart:convert';
import 'dart:developer' as developer;

import 'package:just_signals/just_signals.dart';
import 'package:just_storage/just_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/topic.dart';

/// The topics followed before someone picks their own.
const defaultTopics = [Topic.top, Topic.world, Topic.india, Topic.technology];

/// The reader's text size, as a multiple of the normal size.
const minReaderScale = 0.85;
const maxReaderScale = 1.6;

/// Someone's choices, kept in a just_storage key-value storage.
final class AppSettings {
  AppSettings({required this._storage});

  static const themeKey = 'settings.theme';
  static const topicsKey = 'settings.topics';
  static const hiddenSourcesKey = 'settings.hiddenSources';
  static const readerScaleKey = 'settings.readerScale';
  static const onboardedKey = 'settings.onboarded';

  final JustKeyValueStorage _storage;

  /// Light, dark, or as the device is set; dark (true black) at first.
  final themeMode = Signal<ThemeMode>(ThemeMode.dark);

  /// The topics in "For you", in the order they were picked.
  final followedTopics = Signal<List<Topic>>(defaultTopics);

  /// Sources someone turned off.
  final hiddenSources = Signal<Set<String>>(const {});

  final readerScale = Signal<double>(1);

  /// Whether the first-run topic picker has been answered.
  final onboarded = Signal<bool>(false);

  /// Reads the kept choices; any that can't be read keep their defaults.
  Future<void> load() async {
    try {
      final values = await _storage.readAll();
      themeMode.value = ThemeMode.values.firstWhere(
        (mode) => mode.name == values[themeKey],
        orElse: () => ThemeMode.dark,
      );
      if (values[topicsKey] case final text?) {
        final topics = [
          for (final name in jsonDecode(text) as List<Object?>)
            ?Topic.byName(name as String?),
        ];
        if (topics.isNotEmpty) followedTopics.value = topics;
      }
      if (values[hiddenSourcesKey] case final text?) {
        hiddenSources.value = {
          for (final id in jsonDecode(text) as List<Object?>) id as String,
        };
      }
      if (values[readerScaleKey] case final text?) {
        readerScale.value = (double.tryParse(text) ?? 1).clamp(
          minReaderScale,
          maxReaderScale,
        );
      }
      onboarded.value = values[onboardedKey] == 'true';
    } catch (error, stackTrace) {
      developer.log(
        'Could not read the settings',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await _storage.write(themeKey, mode.name);
  }

  /// Follows [topics], in this order. At least one topic stays followed.
  Future<void> setFollowedTopics(List<Topic> topics) async {
    if (topics.isEmpty) return;
    followedTopics.value = List.unmodifiable(topics);
    await _storage.write(
      topicsKey,
      jsonEncode([for (final topic in topics) topic.name]),
    );
  }

  Future<void> toggleTopic(Topic topic) async {
    final topics = followedTopics.value;
    await setFollowedTopics(
      topics.contains(topic)
          ? [
              for (final other in topics)
                if (other != topic) other,
            ]
          : [...topics, topic],
    );
  }

  Future<void> setSourceShown(String sourceId, {required bool shown}) async {
    final hidden = {...hiddenSources.value};
    if (shown) {
      hidden.remove(sourceId);
    } else {
      hidden.add(sourceId);
    }
    hiddenSources.value = Set.unmodifiable(hidden);
    await _storage.write(hiddenSourcesKey, jsonEncode(hidden.toList()));
  }

  Future<void> setReaderScale(double scale) async {
    readerScale.value = scale.clamp(minReaderScale, maxReaderScale);
    await _storage.write(readerScaleKey, '${readerScale.value}');
  }

  /// Remembers that the first-run picker was answered.
  Future<void> finishOnboarding() async {
    onboarded.value = true;
    await _storage.write(onboardedKey, 'true');
  }

  void dispose() {
    themeMode.dispose();
    followedTopics.dispose();
    hiddenSources.dispose();
    readerScale.dispose();
    onboarded.dispose();
  }
}
