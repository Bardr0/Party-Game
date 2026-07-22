import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import '../marketplace/blocked_users_screen.dart';

/// Pantalla de perfil: username, email y badge Premium/Gratis (leídos de
/// `public.profiles` + `AuthService.currentUser`), botón "Cerrar sesión",
/// acceso a "Cuentas bloqueadas" (ver/deshacer bloqueos de autores del
/// marketplace — reemplaza el placeholder de "Mis colecciones publicadas",
/// que todavía no se ha construido) y placeholder de "Suscripción premium"
/// (Fase 8, pagos).
///
/// Solo debe llegarse acá con sesión activa: el punto de entrada (el ícono
/// de perfil en CollectionsScreen) usa `requireAuth`, así que si no hay
/// sesión se muestra LoginScreen en su lugar, nunca esta pantalla.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.authService, this.profileService});

  /// Inyectables para tests; en la app real usan sus defaults.
  final AuthService? authService;
  final ProfileService? profileService;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final ProfileService _profileService = widget.profileService ?? ProfileService();

  Future<Profile>? _profileFuture;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = _profileService.fetchCurrentProfile();
  }

  void _retry() {
    setState(() {
      _profileFuture = _profileService.fetchCurrentProfile();
    });
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await _authService.signOut();
    } catch (_) {
      // Cerrar sesión es "best effort": aunque falle la llamada de red
      // (o cualquier otro error), no se debe bloquear al usuario para
      // volver a usar el juego local — solo cerramos la sesión localmente.
    }
    if (!mounted) return;
    // Vuelve a la pantalla principal del juego, sin importar desde qué
    // pantalla se haya llegado hasta acá (Colecciones, Login, etc.).
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: PcgColors.cream,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RoundIconButton(
                      icon: '←',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Text('Mi perfil', style: PcgText.heading(size: 24)),
                  ],
                ),
                const SizedBox(height: 20),
                PopIn(
                  child: FutureBuilder<Profile>(
                    future: _profileFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: CircularProgressIndicator(color: PcgColors.ink),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return _buildError(context);
                      }
                      return _buildContent(context, snapshot.data!);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'No se pudo cargar tu perfil. Revisa tu conexión e intenta de nuevo.',
          style: PcgText.body(size: 14, color: PcgColors.primary, weight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        PillButton(label: 'Reintentar', onPressed: _retry),
      ],
    );
  }

  Widget _buildContent(BuildContext context, Profile profile) {
    final email = _authService.currentUser?.email ?? '—';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: PcgColors.white,
            border: Border.all(color: PcgColors.ink, width: pcgBorderW),
            borderRadius: BorderRadius.circular(pcgCardRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      profile.username,
                      style: PcgText.heading(size: 20),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _PremiumBadge(isPremium: profile.isPremium),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                email,
                style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _NavigableSection(
          title: 'Cuentas bloqueadas',
          subtitle: 'Ver o deshacer bloqueos de autores del marketplace',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
          ),
        ),
        const SizedBox(height: 16),
        const _PlaceholderSection(
          title: 'Suscripción premium',
          subtitle: 'Disponible próximamente',
        ),
        const SizedBox(height: 28),
        PillButton(
          key: const Key('signOutButton'),
          label: _signingOut ? 'Cerrando sesión...' : 'Cerrar sesión',
          onPressed: _signingOut ? null : _signOut,
          background: PcgColors.primary,
        ),
      ],
    );
  }
}

class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge({required this.isPremium});

  final bool isPremium;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isPremium ? PcgColors.success : PcgColors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PcgColors.ink, width: 2),
      ),
      child: Text(
        isPremium ? 'Premium' : 'Gratis',
        style: PcgText.heading(
          size: 13,
          color: isPremium ? PcgColors.cream : PcgColors.ink,
          weight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Sección tappable que navega a otra pantalla (ej. "Cuentas bloqueadas"),
/// con el mismo estilo visual que [_PlaceholderSection] pero interactiva.
class _NavigableSection extends StatelessWidget {
  const _NavigableSection({required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PcgColors.white,
          border: Border.all(color: PcgColors.ink, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PcgText.body(size: 15, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.5))),
                ],
              ),
            ),
            Text('›', style: PcgText.heading(size: 20, color: PcgColors.ink.withValues(alpha: 0.5))),
          ],
        ),
      ),
    );
  }
}

/// Placeholder de una sección todavía no construida (marketplace / pagos).
class _PlaceholderSection extends StatelessWidget {
  const _PlaceholderSection({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PcgColors.white,
        border: Border.all(color: PcgColors.ink, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: PcgText.body(size: 15, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.5))),
        ],
      ),
    );
  }
}
