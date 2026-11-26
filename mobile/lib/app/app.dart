import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'router/app_router.dart';
import 'theme/wastewise_theme.dart';

class WasteWiseApp extends ConsumerWidget {
  const WasteWiseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'WasteWise',
      debugShowCheckedModeBanner: false,
      theme: WasteWiseTheme.darkBotanicalTheme,
      darkTheme: WasteWiseTheme.darkBotanicalTheme,
      themeMode: ThemeMode.dark,
      routerConfig: router,
    );
  }
}
