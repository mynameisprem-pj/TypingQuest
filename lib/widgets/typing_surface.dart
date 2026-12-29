import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/keyboard_layout.dart';
import 'touch_keyboard.dart';
import 'virtual_keyboard.dart';

/// How much keyboard help to show.
enum KeyGuide {
  none,

  /// Highlight the next key.
  keys,

  /// Highlight the next key and show the hands.
  hands,
}

/// Single entry point for typing input.
///
/// Listens to the hardware keyboard everywhere, and adds a [TouchKeyboard] on
/// phones and tablets. That keyboard steps aside while a hardware keyboard is
/// in use and comes back on the next touch.
class TypingSurface extends StatefulWidget {
  const TypingSurface({
    super.key,
    required this.child,
    required this.onChar,
    required this.onBackspace,
    this.onDeleteWord,
    this.onTab,
    this.onEnter,
    this.onEscape,
    this.hint,
    this.guide = KeyGuide.none,
    this.enabled = true,
    this.dark = false,
  });

  final Widget child;
  final ValueChanged<String> onChar;
  final VoidCallback onBackspace;
  final VoidCallback? onDeleteWord, onTab, onEnter, onEscape;
  final ValueListenable<KeyHint>? hint;
  final KeyGuide guide;

  /// When false the keyboards are hidden and characters are ignored; Tab,
  /// Enter and Escape still work.
  final bool enabled;
  final bool dark;

  static bool get isTouchDevice =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Whether a hardware keyboard was the last thing used on a touch device.
  static final ValueNotifier<bool> hardwareKeyboard = ValueNotifier(false);

  @override
  State<TypingSurface> createState() => _TypingSurfaceState();
}

class _TypingSurfaceState extends State<TypingSurface> {
  final _focus = FocusNode(debugLabel: 'TypingSurface');
  static final _noHint = ValueNotifier(KeyHint.none);

  @override
  void didUpdateWidget(TypingSurface old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !old.enabled) _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final repeat = event is KeyRepeatEvent;
    final key = event.logicalKey;

    VoidCallback? action;
    if (key == LogicalKeyboardKey.tab) action = widget.onTab;
    if (key == LogicalKeyboardKey.enter) action = widget.onEnter;
    if (key == LogicalKeyboardKey.escape) action = widget.onEscape;
    if (action != null) {
      if (!repeat) action();
      return KeyEventResult.handled;
    }
    if (!widget.enabled) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.backspace) {
      final word = keyboard.isControlPressed ||
          keyboard.isAltPressed ||
          keyboard.isMetaPressed;
      (word ? widget.onDeleteWord ?? widget.onBackspace : widget.onBackspace)();
      return KeyEventResult.handled;
    }

    // Leave browser and system shortcuts alone. AltGr reports Ctrl+Alt on
    // Windows and still produces characters.
    if (keyboard.isMetaPressed ||
        (keyboard.isControlPressed && !keyboard.isAltPressed)) {
      return KeyEventResult.ignored;
    }

    final char = key == LogicalKeyboardKey.space
        ? ' '
        : key == LogicalKeyboardKey.enter
            ? '\n'
            : event.character;
    if (char == null || char.isEmpty || (char != '\n' && char.codeUnitAt(0) < 32)) {
      return KeyEventResult.ignored;
    }
    // Holding a key down is not typing.
    if (repeat) return KeyEventResult.handled;
    if (TypingSurface.isTouchDevice) TypingSurface.hardwareKeyboard.value = true;
    widget.onChar(char);
    return KeyEventResult.handled;
  }

  void _onPointer(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.touch) {
      TypingSurface.hardwareKeyboard.value = false;
    }
    if (widget.enabled && !_focus.hasFocus) _focus.requestFocus();
  }

  Widget _keyboard() {
    final hint = widget.hint ?? _noHint;
    if (TypingSurface.isTouchDevice) {
      return ValueListenableBuilder(
        valueListenable: TypingSurface.hardwareKeyboard,
        builder: (_, hardware, _) => hardware
            ? _physicalGuide(hint)
            : TouchKeyboard(
                hint: hint,
                onChar: widget.onChar,
                onBackspace: widget.onBackspace,
                dark: widget.dark,
                showHint: widget.guide != KeyGuide.none,
                showHands: widget.guide == KeyGuide.hands,
              ),
      );
    }
    return _physicalGuide(hint);
  }

  Widget _physicalGuide(ValueListenable<KeyHint> hint) =>
      widget.guide == KeyGuide.none
          ? const SizedBox.shrink()
          : VirtualKeyboard(
              hint: hint,
              showHands: widget.guide == KeyGuide.hands,
            );

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Listener(
          onPointerDown: _onPointer,
          child: Column(children: [
            Expanded(child: widget.child),
            if (widget.enabled) _keyboard(),
          ]),
        ),
      );
}
