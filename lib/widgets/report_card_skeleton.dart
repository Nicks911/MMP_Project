import 'package:flutter/material.dart';

import '../app/design_tokens.dart';

/// Lightweight animated shimmer placeholder mirroring [ReportCard] while the
/// forum feed is loading or refreshing.
class ReportCardSkeleton extends StatefulWidget {
  const ReportCardSkeleton({super.key, this.showMedia = false});

  final bool showMedia;

  @override
  State<ReportCardSkeleton> createState() => _ReportCardSkeletonState();
}

class _ReportCardSkeletonState extends State<ReportCardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final base = c.surfaceSubtle;
          final highlight = Color.lerp(c.surfaceSubtle, c.border, 0.55)!;
          final shimmerColor = Color.lerp(base, highlight, _pulse.value)!;

          return Card(
            margin: const EdgeInsets.only(bottom: KotaKuLayout.cardGap),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
              side: BorderSide(color: c.border, width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.all(KotaKuLayout.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Bone(
                        width: 38,
                        height: 38,
                        radius: 19,
                        color: shimmerColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FractionallySizedBox(
                              widthFactor: 0.72,
                              child: _Bone(
                                width: double.infinity,
                                height: 13,
                                radius: 6,
                                color: shimmerColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FractionallySizedBox(
                              widthFactor: 0.45,
                              child: _Bone(
                                width: double.infinity,
                                height: 10,
                                radius: 5,
                                color: shimmerColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Bone(
                        width: 72,
                        height: 24,
                        radius: KotaKuLayout.radiusChip,
                        color: shimmerColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Bone(
                    width: double.infinity,
                    height: 16,
                    radius: 6,
                    color: shimmerColor,
                  ),
                  const SizedBox(height: 8),
                  FractionallySizedBox(
                    widthFactor: 0.78,
                    child: _Bone(
                      width: double.infinity,
                      height: 13,
                      radius: 6,
                      color: shimmerColor,
                    ),
                  ),
                  if (widget.showMedia) ...[
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _Bone(
                          width: double.infinity,
                          height: double.infinity,
                          radius: 10,
                          color: shimmerColor,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _Bone(
                        width: 72,
                        height: 22,
                        radius: KotaKuLayout.radiusChip,
                        color: shimmerColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: 0.65,
                          child: _Bone(
                            width: double.infinity,
                            height: 12,
                            radius: 6,
                            color: shimmerColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _Bone(
                        width: 88,
                        height: 34,
                        radius: 999,
                        color: shimmerColor,
                      ),
                      const SizedBox(width: 8),
                      _Bone(
                        width: 66,
                        height: 34,
                        radius: 999,
                        color: shimmerColor,
                      ),
                      const Spacer(),
                      _Bone(
                        width: 34,
                        height: 34,
                        radius: 999,
                        color: shimmerColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({
    required this.width,
    required this.height,
    required this.radius,
    required this.color,
  });

  final double width;
  final double height;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
