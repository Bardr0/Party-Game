import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'env.dart';
import 'game_shell.dart';
import 'services/auth_service.dart';
import 'services/supabase_secure_storage.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Falla rápido y con un mensaje claro si falta algún --dart-define, en vez
  // de arrastrar el problema hasta el primer intento de llamar a Supabase.
  Env.validate();

  await Supabase.initialize(
    url: Env.supabaseUrl,
    // Se mantiene `anonKey` (no `publishableKey`) a propósito, coherente con
    // Env.supabaseAnonKey y con el resto del proyecto; sigue soportado, solo
    // deprecado.
    // ignore: deprecated_member_use
    anonKey: Env.supabaseAnonKey,
    authOptions: FlutterAuthClientOptions(
      // Sesión persistida en almacenamiento seguro (Keystore/Keychain) en
      // vez de shared_preferences (texto plano). Ver services/supabase_secure_storage.dart.
      localStorage: SupabaseSecureStorage(),
      // Detecta automáticamente el deep link io.supabase.flutter://login-callback/
      // (confirmación de email, reset de contraseña) y completa el login sin
      // código adicional. Es el default de FlutterAuthClientOptions, pero se
      // deja explícito para que no dependa de un default implícito. Requiere
      // el intent-filter de AndroidManifest.xml y el CFBundleURLTypes de
      // Info.plist con el mismo scheme.
      detectSessionInUri: true,
    ),
  );

  // Prueba manual de que la capa de servicio quedó lista: en un arranque
  // limpio (sin sesión previa) esto debe imprimir "null". Quitar una vez que
  // haya una pantalla de login real consumiendo AuthService.
  debugPrint('Sesión inicial: ${AuthService().currentSession}');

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
