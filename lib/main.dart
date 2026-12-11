import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_gate.dart';
import 'env.dart';
import 'game_shell.dart';
import 'screens/auth/reset_password_screen.dart';
import 'services/auth_service.dart';
import 'services/supabase_secure_storage.dart';
import 'theme.dart';

/// Navigator raíz, para poder empujar pantallas desde fuera del árbol de
/// widgets (el listener de `authStateChanges` en `_PartyCardGameAppState`),
/// que no tiene un `BuildContext` propio de ningún widget en particular.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Env.offlineMode) {
    // Modo offline (ver Env.offlineMode): se inicializa Supabase con
    // credenciales de relleno, SOLO para que el resto del código que accede
    // a `Supabase.instance.client` sin chequear nada antes (AuthService,
    // MarketplaceService, etc.) no reviente al construirse. No se hace, ni
    // se espera que funcione, ningún llamado de red real contra esto.
    await Supabase.initialize(
      url: 'https://offline-mode.invalid.supabase.co',
      // ignore: deprecated_member_use
      anonKey: 'offline-mode-placeholder',
    );
  } else {
    // Falla rápido y con un mensaje claro si falta algún --dart-define, en
    // vez de arrastrar el problema hasta el primer intento de llamar a
    // Supabase.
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
  }

  // Prueba manual de que la capa de servicio quedó lista: en un arranque
  // limpio (sin sesión previa) esto debe imprimir "null". Quitar una vez que
  // haya una pantalla de login real consumiendo AuthService.
  debugPrint('Sesión inicial: ${AuthService().currentSession}');

  runApp(const PartyCardGameApp());
}

class PartyCardGameApp extends StatefulWidget {
  const PartyCardGameApp({super.key, this.authService});

  /// Inyectable para tests; en la app real usa el `AuthService()` por defecto.
  final AuthService? authService;

  @override
  State<PartyCardGameApp> createState() => _PartyCardGameAppState();
}

class _PartyCardGameAppState extends State<PartyCardGameApp> {
  // Misma instancia para el listener de deep links de acá abajo Y para
  // AuthGate (ver build()) — evita crear dos AuthService separados que de
  // todas formas delegarían al mismo Supabase.instance.client.
  late final AuthService _authService = widget.authService ?? AuthService();
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    // En modo offline no hay login real (ver Env.offlineMode): nunca va a
    // llegar un evento de auth real, así que no tiene sentido escucharlos.
    if (Env.offlineMode) return;
    // supabase_flutter ya detectó y procesó el deep link
    // io.supabase.flutter://login-callback/ (detectSessionInUri en
    // Supabase.initialize); acá solo distinguimos DE CUÁL de los dos flujos
    // vino (confirmación de registro vs. recuperación de contraseña) usando
    // el AuthChangeEvent, sin parsear la URL a mano. Ver la explicación
    // completa en la respuesta donde se agregó este listener.
    _authSubscription = _authService.authStateChanges.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        rootNavigatorKey.currentState?.push(
          phoneFrameRoute((_) => const ResetPasswordScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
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
      // Sin sesión activa, no se puede usar la app: AuthGate muestra
      // LoginScreen en vez de GameShell hasta que haya una. En modo offline
      // (ver Env.offlineMode) se salta AuthGate por completo y se entra
      // directo a GameShell con un userId fijo, sin pedir login — a
      // propósito para compilar un APK de prueba sin backend real.
      home: Scaffold(
        body: Env.offlineMode
            ? const GameShell(userId: 'offline-local')
            : AuthGate(authService: _authService),
      ),
    );
  }
}
