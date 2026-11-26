import 'package:flutter/material.dart';

/// Exact WasteWise Brand Palette & Reference UI Surface Tokens
class WasteWiseColors {
  WasteWiseColors._();

  // Official Core Brand Palette
  static const Color midnightForest = Color(0xFF071A14);
  static const Color richEmerald = Color(0xFF087A50);
  static const Color deepBotanical = Color(0xFF176B48);
  static const Color sageGreen = Color(0xFFB8D4C2);
  static const Color naturalIvory = Color(0xFFF5F5EF);
  static const Color charcoal = Color(0xFF242D29);

  // Reference UI Dark Botanical Elevation Surfaces (derived from Midnight Forest & Deep Botanical)
  static const Color forestDeepest = Color(0xFF05130E);
  static const Color forestSurface = Color(0xFF0E2920);
  static const Color forestCard = Color(0xFF133327);
  static const Color forestCardElevated = Color(0xFF194133);
  static const Color forestBorder = Color(0xFF255040);
  static const Color forestInputFill = Color(0xFF112C22);
  static const Color navBarDark = Color(0xFF071812);

  // Botanical Leaf Accent (for primary pill CTAs, active tabs & chart bars matching design reference)
  static const Color leafStart = Color(0xFF63DC82);
  static const Color leafEnd = Color(0xFF1D9C56);
  static const Color leafBright = Color(0xFF56D478);

  // Selected light card surface (matching "Waste Producer" selected card & Education article cards)
  static const Color sageCardSelected = Color(0xFFD6E6DC);
  static const Color sageCardSelectedEnd = Color(0xFFC1D8CA);

  // Semantic colors (restrained, no neon/purple)
  static const Color warningAmber = Color(0xFFD6A043);
  static const Color errorMuted = Color(0xFFD96459);
  static const Color textMuted = Color(0xFF8FB1A0);

  // Signature Primary CTA Gradient (exact match to design reference screenshot)
  static const LinearGradient primaryCtaGradient = LinearGradient(
    colors: [leafStart, leafEnd],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient heroCardGradient = LinearGradient(
    colors: [Color(0xFF174A36), Color(0xFF0D2E22)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient screenBackdropGradient = LinearGradient(
    colors: [Color(0xFF0A261C), midnightForest, Color(0xFF04110D)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.45, 1.0],
  );
}
