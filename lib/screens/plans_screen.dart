import 'package:flutter/material.dart';

import '../services/profile_service.dart';
import '../theme.dart';
import '../widgets/entrance_animations.dart';
import 'auth/profile_screen.dart';

/// Pantalla de planes: reemplaza al ícono de perfil en el header de
/// `CollectionsScreen` (antes 👤, ahora 💳) como el destino principal de ese
/// botón. El acceso a `ProfileScreen` (username, email, cerrar sesión,
/// cuentas bloqueadas) se movió acá adentro como un link, para no perder esa
/// funcionalidad.
///
/// Todavía NO hay integración de pagos real (Stripe/RevenueCat/Google Play
/// Billing) ni ninguna función de la app gateada de verdad por `is_premium`
/// — solo se usa como badge informativo (ver `ProfileScreen`). Por eso el
/// plan Premium se muestra como "Próximamente": tocar "Elegir Premium" NO
/// marca `is_premium = true` en la base (eso sería regalar premium gratis
/// sin cobrar nada); solo informa que los pagos todavía no están activos.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, this.profileService});

  /// Inyectable para tests; en la app real usa el `ProfileService()` por defecto.
  final ProfileService? profileService;

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late final ProfileService _profileService = widget.profileService ?? ProfileService();

  Future<Profile>? _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _profileService.fetchCurrentProfile();
  }

  void _retry() {
    setState(() => _profileFuture = _profileService.fetchCurrentProfile());
  }

  Future<void> _showComingSoonDialog() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Premium: próximamente'),
        content: const Text(
          'Todavía no habilitamos el cobro de suscripciones. Cuando esté '
          'disponible, vas a poder elegir este plan desde acá mismo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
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
                    RoundIconButton(icon: '←', onPressed: () => Navigator.of(context).pop()),
                    const SizedBox(width: 12),
                    Text('Planes', style: PcgText.heading(size: 24)),
                  ],
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  ),
                  child: Text(
                    'Ver mi perfil →',
                    style: PcgText.body(size: 13, weight: FontWeight.w600, color: PcgColors.tertiary),
                  ),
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
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No se pudo cargar tu plan actual. Revisa tu conexión e intenta de nuevo.',
                              style: PcgText.body(size: 14, color: PcgColors.primary, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: 16),
                            PillButton(label: 'Reintentar', onPressed: _retry),
                          ],
                        );
                      }
                      return _buildPlans(snapshot.data!);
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

  Widget _buildPlans(Profile profile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PlanCard(
          title: 'Gratis',
          badge: profile.isPremium ? null : 'Tu plan actual',
          features: const [
            'Juego local ilimitado, sin conexión',
            'Publicar colecciones en el marketplace',
            'Descargar y calificar colecciones de otros',
          ],
          background: PcgColors.white,
        ),
        const SizedBox(height: 16),
        _PlanCard(
          title: 'Premium',
          badge: profile.isPremium
              ? 'Tu plan actual${profile.premiumExpiresAt != null ? ' · vence ${_formatDate(profile.premiumExpiresAt!)}' : ''}'
              : 'Próximamente',
          features: const ['Beneficios exclusivos (todavía por definir)'],
          background: PcgColors.quaternary,
          trailing: profile.isPremium
              ? null
              : PillButton(
                  label: 'Elegir Premium',
                  onPressed: _showComingSoonDialog,
                  background: PcgColors.tertiary,
                ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.features,
    required this.background,
    this.badge,
    this.trailing,
  });

  final String title;
  final List<String> features;
  final Color background;
  final String? badge;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: PcgColors.ink, width: pcgBorderW),
        borderRadius: BorderRadius.circular(pcgCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: PcgText.heading(size: 20)),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: PcgColors.ink,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: PcgText.body(size: 11, color: PcgColors.cream, weight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final feature in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('✓ ', style: TextStyle(fontWeight: FontWeight.w700)),
                  Expanded(child: Text(feature, style: PcgText.body(size: 14))),
                ],
              ),
            ),
          if (trailing != null) ...[
            const SizedBox(height: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}
