import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'account.dart';

/// Signs in one [way].
class SignInButton extends StatelessWidget {
  const SignInButton(this.way, {super.key, required this.onPressed});

  final SignInWay way;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = 'Sign in with ${way.label}';
    return switch (way) {
      SignInWay.google => FilledButton(
        onPressed: onPressed,
        child: Text(label),
      ),
      // Apple asks for its logo, in black on white or the other way around.
      SignInWay.apple => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            const ExcludeSemantics(
              // The iPhone's own font has the logo.
              child: Text(
                '\uF8FF',
                style: TextStyle(fontFamily: 'CupertinoSystemText'),
              ),
            ),
            Flexible(child: Text(label)),
          ],
        ),
      ),
    };
  }
}

/// Which way to sign in. Asks only when there are several, and gives null when
/// the person backs out.
Future<SignInWay?> pickSignInWay(
  BuildContext context,
  List<SignInWay> ways,
) async {
  if (ways.length == 1) return ways.single;
  return showDialog<SignInWay>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Sign in'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          const Text(sameWayNote, style: quietStyle),
          for (final way in ways)
            SignInButton(way, onPressed: () => Navigator.pop(context, way)),
        ],
      ),
    ),
  );
}

const sameWayNote =
    'If you have a camp on another phone, sign in the same way as there.';
