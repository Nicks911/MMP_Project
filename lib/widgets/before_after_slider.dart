import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import 'platform_image.dart';

/// Interactive Before / After image slider matching `design.md` Section 5:
/// - 16:9 aspect ratio
/// - 2 px vertical white divider line with 36 dp circular handle in the center
/// - 'Sebelum' (top left) and 'Sesudah' (top right) labels on a 75% dark scrim
class BeforeAfterSlider extends StatefulWidget {
  const BeforeAfterSlider({
    super.key,
    required this.beforePath,
    required this.afterPath,
  });

  final String beforePath;
  final String afterPath;

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  double _sliderPosition = 0.5; // 0.0 (all before) to 1.0 (all after)

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final splitX = (width * _sliderPosition).clamp(0.0, width);

          return GestureDetector(
            onHorizontalDragUpdate: (details) {
              setState(() {
                _sliderPosition =
                    (details.localPosition.dx / width).clamp(0.0, 1.0);
              });
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // "Sesudah" / After image (Full background)
                PlatformImage(
                  path: widget.afterPath,
                  fit: BoxFit.cover,
                  cacheWidth: 1080,
                  errorBuilder: (_, _, _) => _buildFallback(c, 'Foto Sesudah'),
                ),

                // "Sebelum" / Before image (Clipped to left side of splitX)
                ClipRect(
                  clipper: _BeforeClipper(splitX),
                  child: PlatformImage(
                    path: widget.beforePath,
                    fit: BoxFit.cover,
                    cacheWidth: 1080,
                    errorBuilder: (_, _, _) => _buildFallback(c, 'Foto Sebelum'),
                  ),
                ),

                // Top scrim labels ("Sebelum" left, "Sesudah" right)
                Positioned(
                  top: 8,
                  left: 8,
                  child: _LabelBadge(label: 'Sebelum'),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: _LabelBadge(label: 'Sesudah'),
                ),

                // Vertical divider line (2 px white)
                Positioned(
                  left: splitX - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 2,
                    color: Colors.white,
                  ),
                ),

                // Center handle (36 dp circular icon button)
                Positioned(
                  left: splitX - 18,
                  top: (height / 2) - 18,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.compare_arrows_rounded,
                      size: 20,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFallback(KotaKuColors c, String label) {
    return Container(
      color: c.surfaceSubtle,
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(color: c.textMuted, fontSize: 13),
      ),
    );
  }
}

class _BeforeClipper extends CustomClipper<Rect> {
  _BeforeClipper(this.splitX);

  final double splitX;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(0, 0, splitX, size.height);
  }

  @override
  bool shouldReclip(covariant _BeforeClipper oldClipper) {
    return oldClipper.splitX != splitX;
  }
}

class _LabelBadge extends StatelessWidget {
  const _LabelBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
