import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

/// A sign-in or reset message from the server or a check (the kit's
/// `[message]` caption, `.cap`, under the form), in crimson because it is
/// an error. Read out as it appears (a live region), since the words, not
/// the colour, carry it.
class AuthMessage extends StatelessWidget {
  const AuthMessage(this.message, {super.key, this.error = true});

  final String message;

  /// False for news (the reset's "code sent"), drawn in the muted colour.
  final bool error;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Text(
        message,
        style: RvmType.caption.copyWith(color: error ? p.danger : p.textMuted),
      ),
    );
  }
}
