import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import '../marketplace/blocked_users_screen.dart';
import '../plans_screen.dart';
import 'auth_text_field.dart';
import 'auth_validators.dart';

/// Pantalla de perfil: username, email y badge Premium/Gratis (leídos de
/// `public.profiles` + `AuthService.currentUser`), botón "Cerrar sesión",
/// acceso a "Cuentas bloqueadas" (ver/deshacer bloqueos de autores del
/// marketplace — reemplaza el placeholder de "Mis colecciones publicadas",
/// que todavía no se ha construido) y acceso a "Suscripción premium"
/// (PlansScreen).
///
/// Con el login obligatorio (ver `AuthGate`) siempre hay sesión activa para
/// cuando se llega acá: el punto de entrada principal es el ícono 💳 de
/// CollectionsScreen, que abre PlansScreen — esta pantalla se alcanza desde
/// ahí ("Ver mi perfil"), no directo desde Colecciones.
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
  bool _deletingAccount = false;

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

  /// Abre el diálogo de edición y, si se guardó un nombre nuevo, vuelve a
  /// pedir el perfil (más simple y menos propenso a errores que armar un
  /// `Profile` actualizado a mano acá).
  Future<void> _editUsername(Profile profile) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _EditUsernameDialog(
        currentUsername: profile.username,
        profileService: _profileService,
      ),
    );
    if (changed == true) _retry();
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

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar cuenta'),
        content: const Text(
          'Esta acción es permanente y no se puede deshacer. Al borrar tu '
          'cuenta se elimina:\n\n'
          '• Todas tus colecciones publicadas en el marketplace (quien ya '
          'las haya descargado conserva su copia local, pero dejan de estar '
          'disponibles para nuevas descargas)\n'
          '• Tu historial de descargas y calificaciones\n'
          '• Tus bloqueos de otros autores\n'
          '• Tu perfil y tus credenciales de acceso\n\n'
          '¿Seguro que quieres continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PcgColors.primary),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Borrar cuenta'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingAccount = true);
    try {
      await _authService.deleteAccount();
      try {
        await _authService.signOut();
      } catch (_) {
        // Best-effort, mismo motivo que en _signOut: la cuenta ya se borró
        // del lado del servidor, solo falta limpiar la sesión local.
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      setState(() => _deletingAccount = false);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('No se pudo borrar la cuenta'),
          content: Text(friendlyAuthError(error)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    }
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
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            profile.username,
                            style: PcgText.heading(size: 20),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          key: const Key('editUsernameButton'),
                          onTap: () => _editUsername(profile),
                          child: Text(
                            '✏️',
                            style: TextStyle(fontSize: 16, color: PcgColors.ink.withValues(alpha: 0.6)),
                          ),
                        ),
                      ],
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
              if (profile.createdAt != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Miembro desde ${_formatDate(profile.createdAt!)}',
                  style: PcgText.body(size: 12, color: PcgColors.ink.withValues(alpha: 0.45)),
                ),
              ],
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
        _NavigableSection(
          title: 'Suscripción premium',
          subtitle: 'Ver planes disponibles',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PlansScreen()),
          ),
        ),
        const SizedBox(height: 28),
        PillButton(
          key: const Key('signOutButton'),
          label: _signingOut ? 'Cerrando sesión...' : 'Cerrar sesión',
          onPressed: _signingOut ? null : _signOut,
          background: PcgColors.primary,
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            key: const Key('deleteAccountButton'),
            onPressed: _deletingAccount ? null : _confirmDeleteAccount,
            child: Text(
              _deletingAccount ? 'Borrando cuenta...' : 'Borrar mi cuenta',
              style: PcgText.body(size: 13, color: PcgColors.primary, weight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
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

/// Diálogo para editar el nombre de usuario. `pop(true)` si se guardó un
/// cambio real (para que ProfileScreen sepa que debe refrescar); `pop(false)`
/// o `pop()` (botón atrás) si se canceló o si el nombre no cambió.
class _EditUsernameDialog extends StatefulWidget {
  const _EditUsernameDialog({required this.currentUsername, required this.profileService});

  final String currentUsername;
  final ProfileService profileService;

  @override
  State<_EditUsernameDialog> createState() => _EditUsernameDialogState();
}

class _EditUsernameDialogState extends State<_EditUsernameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(text: widget.currentUsername);

  bool _saving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final newUsername = _controller.text.trim();
    if (newUsername == widget.currentUsername) {
      Navigator.of(context).pop(false);
      return;
    }

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      await widget.profileService.updateUsername(newUsername);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on UsernameTakenException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorMessage = 'Ese nombre de usuario ya está en uso. Elige otro.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorMessage = 'No se pudo actualizar. Revisa tu conexión e intenta de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar nombre de usuario'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AuthTextField(
              controller: _controller,
              hintText: 'sin_espacios123',
              textInputAction: TextInputAction.done,
              validator: validateUsername,
              onSubmitted: (_) => _submit(),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                style: PcgText.body(size: 13, color: PcgColors.primary, weight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando...' : 'Guardar'),
        ),
      ],
    );
  }
}
