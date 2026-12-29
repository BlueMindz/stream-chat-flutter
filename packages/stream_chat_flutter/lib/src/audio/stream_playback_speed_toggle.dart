import 'package:flutter/material.dart';

import '../../stream_chat_flutter.dart';

/// The playback speeds available for a voice recording.
///
/// See also:
///
///  * [StreamPlaybackSpeedToggle], which cycles through these speeds.
enum StreamPlaybackSpeed {
  /// Normal speed (1x).
  x1(1, 'x1'),

  /// One and a half times the normal speed (1.5x).
  x1_5(1.5, 'x1.5'),

  /// Double speed (2x).
  x2(2, 'x2'),

  /// Half speed (0.5x).
  x0_5(0.5, 'x0.5'),
  ;

  const StreamPlaybackSpeed(this.speed, this.label);

  /// The speed every voice recording plays at.
  ///
  /// Updated when a speed is chosen on any voice recording. It starts at [x1]
  /// each time the app launches; to keep the choice across launches, listen to
  /// it to save the speed, and set its value at startup to restore it.
  static final ValueNotifier<StreamPlaybackSpeed> preferred = ValueNotifier(x1);

  /// The numeric speed multiplier (e.g. 1.0, 1.5, 2.0, 0.5).
  final double speed;

  /// The display label for this speed (e.g. "x1", "x1.5", "x2", "x0.5").
  final String label;

  /// The next speed in the cycle: x1 → x1.5 → x2 → x0.5 → x1.
  StreamPlaybackSpeed get next => switch (this) {
    StreamPlaybackSpeed.x1 => StreamPlaybackSpeed.x1_5,
    StreamPlaybackSpeed.x1_5 => StreamPlaybackSpeed.x2,
    StreamPlaybackSpeed.x2 => StreamPlaybackSpeed.x0_5,
    StreamPlaybackSpeed.x0_5 => StreamPlaybackSpeed.x1,
  };
}

/// A pill-shaped button that displays a playback speed and cycles to the next
/// one when tapped.
///
/// {@tool snippet}
///
/// Display a playback speed toggle:
///
/// ```dart
/// StreamPlaybackSpeedToggle(
///   value: _currentSpeed,
///   onChanged: (speed) => setState(() => _currentSpeed = speed),
/// )
/// ```
/// {@end-tool}
///
/// See also:
///
///  * [StreamPlaybackSpeedToggleTheme], for customizing the toggle's appearance.
///  * [streamChatComponentBuilders], for replacing the toggle entirely.
class StreamPlaybackSpeedToggle extends StatelessWidget {
  /// Creates a playback speed toggle.
  StreamPlaybackSpeedToggle({
    super.key,
    required StreamPlaybackSpeed value,
    ValueChanged<StreamPlaybackSpeed>? onChanged,
    StreamPlaybackSpeedToggleStyle? style,
  }) : props = .new(value: value, onChanged: onChanged, style: style);

  /// The properties that configure this toggle.
  final StreamPlaybackSpeedToggleProps props;

  @override
  Widget build(BuildContext context) {
    final builder = context.chatComponentBuilder<StreamPlaybackSpeedToggleProps>();
    if (builder != null) return builder(context, props);
    return DefaultStreamPlaybackSpeedToggle(props: props);
  }
}

/// Properties for configuring a [StreamPlaybackSpeedToggle].
///
/// See also:
///
///  * [StreamPlaybackSpeedToggle], which uses these properties.
///  * [DefaultStreamPlaybackSpeedToggle], the default implementation.
class StreamPlaybackSpeedToggleProps {
  /// Creates properties for a playback speed toggle.
  const StreamPlaybackSpeedToggleProps({
    required this.value,
    this.onChanged,
    this.style,
  });

  /// The current playback speed.
  final StreamPlaybackSpeed value;

  /// Called with the next speed when the toggle is tapped.
  ///
  /// If null, the toggle is disabled.
  final ValueChanged<StreamPlaybackSpeed>? onChanged;

  /// The style overrides for this toggle.
  ///
  /// These take precedence over the inherited [StreamPlaybackSpeedToggleTheme].
  final StreamPlaybackSpeedToggleStyle? style;
}

/// The default implementation of [StreamPlaybackSpeedToggle].
///
/// See also:
///
///  * [StreamPlaybackSpeedToggle], the public API widget.
///  * [StreamPlaybackSpeedToggleProps], which configures this widget.
class DefaultStreamPlaybackSpeedToggle extends StatelessWidget {
  /// Creates a default playback speed toggle.
  const DefaultStreamPlaybackSpeedToggle({super.key, required this.props});

  /// The properties that configure this toggle.
  final StreamPlaybackSpeedToggleProps props;

  @override
  Widget build(BuildContext context) {
    final defaults = _StreamPlaybackSpeedToggleDefaults(context);
    final inheritedStyle = context.streamPlaybackSpeedToggleTheme.style;
    final style = inheritedStyle?.merge(props.style) ?? props.style;

    final effectiveBorderColor = style?.borderColor ?? defaults.borderColor;

    return TextButton(
      onPressed: switch (props.onChanged) {
        final onChanged? => () => onChanged(props.value.next),
        _ => null,
      },
      style: ButtonStyle(
        visualDensity: VisualDensity.standard,
        tapTargetSize: style?.tapTargetSize ?? defaults.tapTargetSize,
        backgroundColor: style?.backgroundColor ?? defaults.backgroundColor,
        foregroundColor: style?.foregroundColor ?? defaults.foregroundColor,
        overlayColor: style?.overlayColor ?? defaults.overlayColor,
        elevation: style?.elevation ?? defaults.elevation,
        side: WidgetStateProperty.resolveWith((states) {
          final color = effectiveBorderColor.resolve(states);
          if (color == null) return null;
          return BorderSide(color: color);
        }),
        shape: .all(style?.shape ?? defaults.shape),
        minimumSize: .all(style?.minimumSize ?? defaults.minimumSize),
        maximumSize: .all(style?.maximumSize ?? defaults.maximumSize),
        padding: .all(style?.padding ?? defaults.padding),
        textStyle: style?.textStyle ?? defaults.textStyle,
      ),
      child: MediaQuery.withNoTextScaling(
        child: Text(props.value.label),
      ),
    );
  }
}

// Default style values for [DefaultStreamPlaybackSpeedToggle], resolved from
// the current theme.
class _StreamPlaybackSpeedToggleDefaults extends StreamPlaybackSpeedToggleStyle {
  _StreamPlaybackSpeedToggleDefaults(this._context);

  final BuildContext _context;

  late final _colorScheme = _context.streamColorScheme;
  late final _textTheme = _context.streamTextTheme;
  late final _spacing = _context.streamSpacing;
  late final _radius = _context.streamRadius;

  @override
  WidgetStateProperty<Color> get backgroundColor => .all(StreamColors.transparent);

  @override
  WidgetStateProperty<Color> get foregroundColor => .resolveWith((states) {
    if (states.contains(WidgetState.disabled)) return _colorScheme.textDisabled;
    return _colorScheme.textPrimary;
  });

  @override
  WidgetStateProperty<Color> get borderColor => .resolveWith((states) {
    if (states.contains(WidgetState.disabled)) return _colorScheme.borderDisabled;
    return _colorScheme.borderDefault;
  });

  @override
  WidgetStateProperty<Color> get overlayColor => .resolveWith((states) {
    if (states.contains(WidgetState.pressed)) return _colorScheme.backgroundPressed;
    if (states.contains(WidgetState.hovered)) return _colorScheme.backgroundHover;
    return StreamColors.transparent;
  });

  @override
  WidgetStateProperty<double> get elevation => .all(0);

  @override
  WidgetStateProperty<TextStyle> get textStyle => .all(_textTheme.metadataEmphasis);

  @override
  OutlinedBorder get shape => RoundedRectangleBorder(borderRadius: .all(_radius.max));

  @override
  EdgeInsetsGeometry get padding => .symmetric(vertical: _spacing.xxs);

  @override
  Size get minimumSize => const Size(40, 24);

  @override
  Size get maximumSize => const Size.fromWidth(40);

  @override
  MaterialTapTargetSize get tapTargetSize => .padded;
}
