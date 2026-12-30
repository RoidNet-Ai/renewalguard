import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Android's back button, in the one shape this app is held to.
///
/// The rule, in the order the person meets it:
///
/// * On a tab that is not the first one, back returns to the first tab. It
///   does not leave the app: a person who wandered into settings and presses
///   back wants the screen they started on, not the launcher.
/// * On the first tab, the first press warns and stays. The second press
///   inside [window] leaves. A press after the window has closed is a first
///   press again, so a stray press minutes apart never closes anything.
/// * Every screen that was pushed on top - an editor, a record, the paywall -
///   is a route above this one, so the navigator pops it before this guard is
///   ever consulted. Back there goes one step back and can never exit.
///
/// The guard sits under the navigator on purpose. A guard that sat above it
/// would have to re-implement route popping, and would get the sheet and the
/// editor wrong the first time a new route was added.
class BackGuard extends StatefulWidget {
  const BackGuard({
    super.key,
    required this.atHome,
    required this.onLeaveTab,
    required this.hint,
    required this.child,
    this.window = const Duration(seconds: 2),
  });

  /// True when the first tab is the one showing.
  final bool atHome;

  /// Called instead of leaving, when a tab other than the first one is open.
  final VoidCallback onLeaveTab;

  /// The warning a first press shows, in the app's current language.
  final String hint;

  /// How long a second press still counts as the second press.
  final Duration window;

  final Widget child;

  @override
  State<BackGuard> createState() => _BackGuardState();
}

class _BackGuardState extends State<BackGuard> {
  DateTime? _lastPress;

  void _onBack() {
    if (!widget.atHome) {
      // A tab, not the app: back is a move to the first tab and nothing else.
      _lastPress = null;
      widget.onLeaveTab();
      return;
    }
    final now = clock.now();
    final last = _lastPress;
    if (last != null && now.difference(last) <= widget.window) {
      _lastPress = null;
      SystemNavigator.pop();
      return;
    }
    _lastPress = now;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(widget.hint), duration: widget.window),
      );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Never let the system take the route: every press is answered here.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onBack();
      },
      child: widget.child,
    );
  }
}
