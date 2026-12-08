import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/state/settings.dart';
import 'package:news_online/app/theme.dart';
import 'package:news_online/app/ui/settings_page.dart';

/// The first screen: pick the topics for "For you".
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _settings = JustDi.get<AppSettings>();
  late var _picked = [..._settings.followedTopics.peek()];

  Future<void> _toggle(Topic topic) async {
    setState(() {
      _picked = _picked.contains(topic)
          ? [
              for (final other in _picked)
                if (other != topic) other,
            ]
          : [..._picked, topic];
    });
  }

  Future<void> _start() async {
    await _settings.setFollowedTopics(_picked);
    await _settings.finishOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: brandColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.newspaper,
                      size: 38,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text(
                      'Welcome to News Online',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pick the topics you care about. They make up your “For you” '
                    'page, and you can change them any time in Settings.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TopicChips(followed: _picked, onToggle: _toggle),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _picked.isEmpty
                          ? null
                          : () => unawaited(_start()),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(
                        _picked.isEmpty
                            ? 'Pick at least one topic'
                            : 'Show my news',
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
}
