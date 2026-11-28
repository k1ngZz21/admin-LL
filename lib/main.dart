import 'package:flutter/material.dart';

import 'data/admin_store.dart';
import 'glassy/glassy.dart';
import 'screens/admin_shell.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(AdminApp(store: AdminStore()));
}

/// The LearnLite Admin console (UI demo, no backend). It has exactly two
/// destinations: the login screen and the admin interface ([AdminShell]).
/// The admin interface is shown only in [AdminAuthState.authenticated].
class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.store});

  final AdminStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LearnLite Admin',
      debugShowCheckedModeBanner: false,
      theme: glassyTheme(),
      builder: (context, child) => GlassBackground(child: child!),
      home: ListenableBuilder(
        listenable: store,
        builder: (context, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: switch (store.authState) {
            AdminAuthState.authenticated when store.signedIn =>
              AdminShell(key: const ValueKey('shell'), store: store),
            _ => LoginScreen(key: const ValueKey('login'), store: store),
          },
        ),
      ),
    );
  }
}
