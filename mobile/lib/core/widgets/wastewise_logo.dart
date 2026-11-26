import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../app/theme/wastewise_colors.dart';

/// Custom-drawn two-leaf botanical emblem matching the WasteWise reference screenshot
class WasteWiseLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;

  const WasteWiseLogo({
    super.key,
    this.size = 54,
    this.showWordmark = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(size * 1.15, size),
          painter: _WasteWiseLeafPainter(),
        ),
        if (showWordmark) ...[
          const SizedBox(height: 10),
          const Text(
            'WasteWise',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: WasteWiseColors.naturalIvory,
              letterSpacing: -0.6,
            ),
          ),
        ],
      ],
    );
  }
}

class _WasteWiseLeafPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Right larger leaf
    final rightPaint = Paint()
      ..shader = const LinearGradient(
        colors: [WasteWiseColors.leafStart, WasteWiseColors.richEmerald],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ).createShader(Rect.fromLTWH(w * 0.35, 0, w * 0.65, h));

    final rightPath = Path()
      ..moveTo(w * 0.44, h * 0.90)
      ..quadraticBezierTo(w * 0.42, h * 0.25, w * 0.96, h * 0.06)
      ..quadraticBezierTo(w * 0.96, h * 0.78, w * 0.44, h * 0.90)
      ..close();
    canvas.drawPath(rightPath, rightPaint);

    // Left smaller leaf
    final leftPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF7BE594), WasteWiseColors.deepBotanical],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, h * 0.2, w * 0.5, h * 0.7));

    final leftPath = Path()
      ..moveTo(w * 0.42, h * 0.88)
      ..quadraticBezierTo(w * 0.05, h * 0.74, w * 0.06, h * 0.28)
      ..quadraticBezierTo(w * 0.45, h * 0.38, w * 0.42, h * 0.88)
      ..close();
    canvas.drawPath(leftPath, leftPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Midnight Forest botanical gradient backdrop with soft ambient radial forest depth
class WasteWiseBackground extends StatelessWidget {
  final Widget child;
  final bool showSubtleGlow;

  const WasteWiseBackground({
    super.key,
    required this.child,
    this.showSubtleGlow = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: WasteWiseColors.screenBackdropGradient,
      ),
      child: Stack(
        children: [
          if (showSubtleGlow)
            Positioned(
              top: -120,
              right: -90,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      WasteWiseColors.deepBotanical.withValues(alpha: 0.24),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Smart media renderer supporting bundled editorial assets, base64 data URIs, and remote URLs
class MediaImage extends StatelessWidget {
  final String? url;
  final String fallbackAsset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const MediaImage({
    super.key,
    this.url,
    this.fallbackAsset = 'assets/images/pet_bottles.jpg',
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  static String? resolveBundledAsset(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('assets/')) return url;
    switch (url) {
      case 'asset://pet_bottles':
        return 'assets/images/pet_bottles.jpg';
      case 'asset://organic_waste':
        return 'assets/images/organic_waste.jpg';
      case 'asset://cardboard_paper':
        return 'assets/images/cardboard_paper.jpg';
      case 'asset://collection_truck':
        return 'assets/images/collection_truck.jpg';
      case 'asset://sorting_bins_team':
        return 'assets/images/sorting_bins_team.png';
      case 'asset://wastewise_team':
        return 'assets/images/wastewise_team.png';
      case 'asset://onboarding_advocate':
        return 'assets/images/onboarding_advocate.png';
      case 'asset://dewy_leaf':
        return 'assets/images/dewy_leaf.png';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget img;
    final asset = resolveBundledAsset(url);

    if (asset != null) {
      img = Image.asset(asset, width: width, height: height, fit: fit);
    } else if (url != null && url!.startsWith('data:image')) {
      try {
        final b64 = url!.split(',').last;
        img = Image.memory(base64Decode(b64), width: width, height: height, fit: fit);
      } catch (_) {
        img = Image.asset(fallbackAsset, width: width, height: height, fit: fit);
      }
    } else if (url != null && url!.startsWith('http')) {
      img = CachedNetworkImage(
        imageUrl: url!,
        width: width,
        height: height,
        fit: fit,
        placeholder: (_, __) => Container(
          width: width,
          height: height,
          color: WasteWiseColors.forestCard,
          child: const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: WasteWiseColors.leafBright,
              ),
            ),
          ),
        ),
        errorWidget: (_, __, ___) => Image.asset(fallbackAsset, width: width, height: height, fit: fit),
      );
    } else {
      img = Image.asset(fallbackAsset, width: width, height: height, fit: fit);
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: img);
    }
    return img;
  }
}
