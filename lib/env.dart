/// Variables de entorno de la app, inyectadas en tiempo de compilación vía
/// `--dart-define` (nunca hardcodeadas ni leídas de un archivo en runtime).
///
/// Ejemplo:
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=xxxx
///
/// Ver .env.example para la lista completa y cómo obtener estos valores.
class Env {
  Env._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Modo 100% local, sin backend: la app no exige login (entra directo a
  /// `GameShell`) y no depende de credenciales reales de Supabase. Pensado
  /// para compilar un APK de prueba sin pasarle `SUPABASE_URL`/
  /// `SUPABASE_ANON_KEY` reales — se activa con
  /// `--dart-define=OFFLINE_MODE=true`. En `false` (el default, y lo que
  /// usa cualquier build que no pase ese define) la app funciona exactamente
  /// igual que antes: login obligatorio y Supabase real.
  static const bool offlineMode = bool.fromEnvironment('OFFLINE_MODE');

  /// Lanza una excepción clara si falta alguna variable requerida. Debe
  /// llamarse al inicio de `main()`, antes de usar cualquier valor de [Env],
  /// para detectar de inmediato un `--dart-define` olvidado en vez de fallar
  /// más tarde con un error críptico de red/autenticación.
  static void validate() {
    final missing = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Faltan variables de entorno requeridas: ${missing.join(', ')}.\n'
        'Pasa cada una con --dart-define al correr `flutter run` o '
        '`flutter build`, por ejemplo:\n'
        '  flutter run --dart-define=SUPABASE_URL=... '
        '--dart-define=SUPABASE_ANON_KEY=...\n'
        'Ver .env.example en la raíz del repo para más detalles.',
      );
    }
  }
}
