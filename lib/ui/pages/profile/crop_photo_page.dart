import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Frames a picked picture inside the round profile photo. Pops with the
/// cropped bytes, or with nothing if the user backs out.
class CropPhotoPage extends StatefulWidget {
  const CropPhotoPage({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  State<CropPhotoPage> createState() => _CropPhotoPageState();
}

/// Crop never reports a decoding failure, so the file is tried first with the
/// same parser it uses.
bool _canRead(Uint8List bytes) {
  try {
    defaultImageParser(bytes);
    return true;
  } catch (_) {
    return false;
  }
}

class _CropPhotoPageState extends State<CropPhotoPage> {
  /// Plenty for an avatar, and keeps the upload well under the server's limit.
  static const int _outputWidth = 512;

  final CropController _controller = CropController();
  bool _readable = false;
  bool _ready = false;
  bool _cropping = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final readable = await compute(_canRead, widget.bytes);
    if (!mounted) return;
    if (readable) {
      setState(() => _readable = true);
      return;
    }
    showMessage(context, 'We couldn\'t read that picture. Try another one.',
        error: true);
    _close(null);
  }

  /// The user may already have left while the picture was being processed.
  void _close(Uint8List? result) {
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.pop(context, result);
    }
  }

  Future<void> _finish(Uint8List cropped) async {
    var result = cropped;
    try {
      final codec =
          await ui.instantiateImageCodec(cropped, targetWidth: _outputWidth);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      if (data != null) result = data.buffer.asUint8List();
    } catch (_) {
      // The full-size crop is still a valid photo.
    }
    if (mounted) _close(result);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const placeholder = Center(child: Skeleton.circle(240));
    return Scaffold(
      appBar: AppBar(title: const Text('Crop photo')),
      body: SafeArea(
        top: false,
        child: ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: !_readable
                    ? placeholder
                    : Crop(
                        image: widget.bytes,
                        controller: _controller,
                        withCircleUi: true,
                        interactive: true,
                        fixCropRect: true,
                        initialRectBuilder: (viewport, _) => Rect.fromCircle(
                          center: viewport.center,
                          radius: viewport.shortestSide / 2 - Space.gutter,
                        ),
                        cornerDotBuilder: (_, __) => const SizedBox.shrink(),
                        baseColor: c.bg,
                        maskColor: Colors.black.withOpacity(0.6),
                        progressIndicator: placeholder,
                        onStatusChanged: (status) {
                          if (mounted && status == CropStatus.ready) {
                            setState(() => _ready = true);
                          }
                        },
                        onCropped: _finish,
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Space.gutter, Space.md, Space.gutter, Space.lg),
                child: Column(
                  children: [
                    Text(
                      'Pinch to zoom, drag to move',
                      textAlign: TextAlign.center,
                      style: context.type.caption,
                    ),
                    const SizedBox(height: Space.md),
                    AppButton(
                      label: 'Use photo',
                      loading: _cropping,
                      onPressed: _ready
                          ? () {
                              setState(() => _cropping = true);
                              _controller.crop();
                            }
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
