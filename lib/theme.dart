import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta y estilos calcados de `legacy/Party Card Game.dc.html`
/// (cardStyle: 'punchy', accentPalette por defecto; ver legacy/README.md).
class PcgColors {
  PcgColors._();

  static const Color ink = Color(0xFF221935);
  static const Color cream = Color(0xFFFFF4E0);
  static const Color white = Colors.white;

  static const Color primary = Color(0xFFFF2E63);
  static const Color secondary = Color(0xFFFF8A00);
  static const Color tertiary = Color(0xFF2F6FED);
  static const Color quaternary = Color(0xFFFFD23F);
  static const Color success = Color(0xFF1FAA59);

  static const List<Color> coverColors = [secondary, tertiary, quaternary, primary, success];

  static const Color breakBg = Color(0xFFE7F1FF);
  static const Color normalBg = Color(0xFFFFE8D6);
  static const Color probableBg = Color(0xFFDCEBFF);
}

class PcgText {
  PcgText._();

  static TextStyle heading({double size = 22, Color color = PcgColors.ink, FontWeight weight = FontWeight.w700}) {
    return GoogleFonts.fredoka(fontSize: size, color: color, fontWeight: weight);
  }

  static TextStyle body({double size = 15, Color color = PcgColors.ink, FontWeight weight = FontWeight.w400}) {
    return GoogleFonts.poppins(fontSize: size, color: color, fontWeight: weight);
  }
}

const double pcgBorderW = 3;
const double pcgCardBorderW = 4;
const double pcgCardRadius = 18.0;

BoxShadow pcgHardShadow({double dx = 5, double dy = 5}) {
  return BoxShadow(offset: Offset(dx, dy), blurRadius: 0, color: PcgColors.ink);
}

/// Ancho de cada tarjeta de un grid de colecciones (usado por
/// `CollectionsScreen` y `MarketplaceScreen`) a partir del ancho disponible.
/// Antes era siempre `(maxWidth - spacing) / 2`: fijo a 2 columnas sin
/// importar el ancho real, lo que dejaba las tarjetas muy apretadas en
/// celulares angostos (320-360dp, sobre todo con el riel lateral de
/// `CollectionsScreen` restando ancho) y desproporcionadamente grandes en
/// pantallas anchas (tablets). Acá el número de columnas se deriva del
/// ancho real, manteniendo cada tarjeta por lo menos tan ancha como
/// [minCardWidth], entre 2 y 4 columnas.
double gridItemWidth(double maxWidth, {double spacing = 12, double minCardWidth = 150}) {
  final columns = ((maxWidth + spacing) / (minCardWidth + spacing)).floor().clamp(2, 4);
  return (maxWidth - spacing * (columns - 1)) / columns;
}

/// Botón píldora con borde de 3px y sombra dura, igual que los botones
/// principales del HTML de referencia.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.background = PcgColors.primary,
    this.foreground = PcgColors.cream,
    this.withShadow = true,
    this.shadowOffset = const Offset(5, 5),
    this.padding = const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
    this.fontSize = 16,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final bool withShadow;
  final Offset shadowOffset;
  final EdgeInsets padding;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: disabled ? const Color(0xFF9B9B9B) : background,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: PcgColors.ink, width: pcgBorderW),
          boxShadow: withShadow ? [pcgHardShadow(dx: shadowOffset.dx, dy: shadowOffset.dy)] : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: PcgText.heading(size: fontSize, color: foreground, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Círculo con borde de 3px, usado para el botón "atrás".
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onPressed});

  final String icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: PcgColors.cream,
          shape: BoxShape.circle,
          border: Border.all(color: PcgColors.ink, width: pcgBorderW),
        ),
        alignment: Alignment.center,
        child: Text(icon, style: const TextStyle(fontSize: 18)),
      ),
    );
  }
}

/// Enmarca la app en una "tarjeta de teléfono" centrada de 480px sobre fondo
/// navy en pantallas anchas (web/desktop); en móvil ocupa toda la pantalla.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PcgColors.ink,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ColoredBox(
            color: PcgColors.cream,
            // Protege contra notch/cámara perforada/barra de estado arriba y
            // barra de gestos/home indicator abajo en CUALQUIER celular: sin
            // esto, las pantallas que dependen solo de `PhoneFrame` (la
            // mayoría del juego) quedaban con su contenido pegado al borde
            // físico de la pantalla. Es seguro anidarlo con el `SafeArea`
            // propio de las pantallas que ya lo tienen (login, perfil,
            // planes, etc.): el externo consume el padding real y el interno
            // no vuelve a aplicar nada.
            child: SafeArea(child: child),
          ),
        ),
      ),
    );
  }
}

/// Empuja [builder] envuelto en un [PhoneFrame] — usar en vez de
/// `MaterialPageRoute` puro para CUALQUIER pantalla que se navegue con
/// `Navigator.push` desde dentro de la app (marketplace, perfil, planes,
/// login, etc.).
///
/// `GameShell.build()` envuelve en `PhoneFrame` su propio `content` (el
/// switch interno de pantallas: colecciones, detalle de colección, jugar...),
/// pero eso NO alcanza a las pantallas empujadas con `Navigator.push`: esas
/// reemplazan la pantalla COMPLETA del único `Navigator` de la app (el de
/// `MaterialApp` en `main.dart`), por fuera del `PhoneFrame` de `GameShell` —
/// sin este wrapper, quedan ocupando el ancho completo del navegador en vez
/// de los mismos 480px "de teléfono" que el resto de la app.
Route<T> phoneFrameRoute<T>(WidgetBuilder builder) {
  return MaterialPageRoute<T>(builder: (context) => PhoneFrame(child: builder(context)));
}
