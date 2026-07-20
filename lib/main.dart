import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'game_shell.dart';
import 'theme.dart';

void main() {
  runApp(const PartyCardGameApp());
}

class PartyCardGameApp extends StatelessWidget {
  const PartyCardGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Party Card Game',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: PcgColors.ink,
        colorScheme: ColorScheme.fromSeed(
          seedColor: PcgColors.primary,
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: const Scaffold(
        body: GameShell(),
      ),
    );
  }
}
