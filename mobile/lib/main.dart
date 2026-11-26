import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF071812),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Gracefully initialize Firebase Cloud Messaging when native google-services config is present
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase credentials not configured locally yet; app operates normally without FCM
  }

  runApp(const ProviderScope(child: WasteWiseApp()));
}
