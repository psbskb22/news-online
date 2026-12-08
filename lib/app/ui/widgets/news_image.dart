import 'package:material_ui/material_ui.dart';

/// A story's picture: a calm placeholder while it loads, a fade when it
/// arrives, and an icon when there's none or it won't load.
///
/// Pictures are decoded at the size they're shown, not the size they were
/// published, to save memory. On the web, pictures from sites that don't
/// allow reading them are shown as plain `<img>` elements.
class NewsImage extends StatelessWidget {
  const NewsImage({super.key, required this.url, this.borderRadius});

  final String? url;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final picture = LayoutBuilder(
      builder: (context, constraints) {
        final url = this.url;
        if (url == null || url.isEmpty) return const _NoPicture();
        final ratio = MediaQuery.devicePixelRatioOf(context);
        final width = constraints.maxWidth.isFinite
            ? (constraints.maxWidth * ratio).round()
            : null;
        return Image.network(
          url,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: width,
          excludeFromSemantics: true,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          frameBuilder: (context, child, frame, synchronous) {
            if (synchronous) return child;
            return Stack(
              fit: StackFit.expand,
              children: [
                const Skeleton(),
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  child: child,
                ),
              ],
            );
          },
          errorBuilder: (context, error, stackTrace) => const _NoPicture(),
        );
      },
    );
    final radius = borderRadius;
    return radius == null
        ? picture
        : ClipRRect(borderRadius: radius, child: picture);
  }
}

class _NoPicture extends StatelessWidget {
  const _NoPicture();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.newspaper_outlined,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

/// A grey block standing in for content that's loading. It pulses gently,
/// unless the device asks for less motion.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height, this.radius = 0});

  final double? width;
  final double? height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.55,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return FadeTransition(
      opacity: _pulse,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}
