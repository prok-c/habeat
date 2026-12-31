import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a PNG with this file name to another app. Tests set their own.
final sharePictureProvider =
    Provider<Future<void> Function(String name, Uint8List png)>(
      (ref) => _sharePicture,
    );

Future<void> _sharePicture(String name, Uint8List png) async {
  final folder = await (await getTemporaryDirectory()).createTemp('share');
  try {
    final file = File('${folder.path}/$name');
    await file.writeAsBytes(png);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
    );
  } finally {
    // The share screen works with a copy of its own.
    await folder.delete(recursive: true);
  }
}

/// Shows [child] with a button under it that shares it as a picture.
class SharePicture extends ConsumerStatefulWidget {
  const SharePicture({
    super.key,
    required this.name,
    this.width,
    required this.child,
  });

  /// The file name, without `.png`.
  final String name;

  /// Lays the picture out this wide and scales it to the screen, so that it
  /// comes out the same on every phone. This needs a box with a height, in
  /// which the whole picture and the button fit. Null takes the width there
  /// is, and any height.
  final double? width;
  final Widget child;

  @override
  ConsumerState<SharePicture> createState() => _SharePictureState();
}

class _SharePictureState extends ConsumerState<SharePicture> {
  final _picture = GlobalKey();
  var _busy = false;

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final picture =
          _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await picture.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await ref.read(sharePictureProvider)(
        '${widget.name}.png',
        data!.buffer.asUint8List(),
      );
    } on Exception catch (error) {
      debugPrint('Sharing ${widget.name} failed: $error');
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text("Couldn't share the picture. Please try again."),
          ),
        );
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final picture = RepaintBoundary(key: _picture, child: widget.child);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (widget.width case final width?)
          Flexible(
            child: FittedBox(
              child: SizedBox(width: width, child: picture),
            ),
          )
        else
          picture,
        FilledButton(
          onPressed: _busy ? null : _share,
          child: Text(_busy ? 'One moment...' : 'Share as a picture'),
        ),
      ],
    );
  }
}
