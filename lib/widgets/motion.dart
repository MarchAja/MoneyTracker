import 'dart:math';

import 'package:material_ui/material_ui.dart';

const _curve = Cubic(.16, 1, .3, 1);

/// Plays its animation each time [active] turns true, e.g. when a tab is shown.
/// With reduced motion everything is simply in place.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_EntranceScope>()?.animation ??
      kAlwaysCompleteAnimation;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  void _play() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && widget.active) {
      _started = true;
      _play();
    }
  }

  @override
  void didUpdateWidget(Entrance old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _started = true;
      _play();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _EntranceScope(animation: _controller, child: widget.child);
}

class _EntranceScope extends InheritedWidget {
  const _EntranceScope({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_EntranceScope old) => animation != old.animation;
}

/// Fades and slides up, later for a higher [index].
class Rise extends StatelessWidget {
  const Rise(this.index, {super.key, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curve = Interval(min(index * .08, .4), 1, curve: _curve);
    return AnimatedBuilder(
      animation: Entrance.of(context),
      child: child,
      builder: (context, child) {
        final t = curve.transform(Entrance.of(context).value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Shrinks a little while touched.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child});

  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _down = false;

  void _set(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !MediaQuery.disableAnimationsOf(context) ? .96 : 1,
      duration: const Duration(milliseconds: 250),
      curve: _curve,
      child: widget.child,
    ),
  );
}

/// Counts from the previous value to [value].
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.builder});

  final int value;
  final Widget Function(int value) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: IntTween(begin: 0, end: value),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 1400),
    curve: Curves.easeOutCubic,
    builder: (context, shown, _) => builder(shown),
  );
}

/// Breathes a few times to draw the eye, then rests.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child});

  final Widget child;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _controller.drive(
      Animatable.fromCallback((t) => 1 + .02 * sin(t * 3 * pi).abs()),
    ),
    child: widget.child,
  );
}
