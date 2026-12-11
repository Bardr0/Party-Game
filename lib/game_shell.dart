import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'screens/collections_screen.dart';
import 'screens/new_card_screen.dart';
import 'screens/new_pack_screen.dart';
import 'screens/pack_detail_screen.dart';
import 'screens/players_screen.dart';
import 'screens/play_screen.dart';
import 'screens/setup_screen.dart';
import 'services/marketplace_error_messages.dart';
import 'services/marketplace_service.dart';
import 'services/rating_service.dart';
import 'services/require_auth.dart';
import 'theme.dart';
import 'widgets/rating_dialog.dart';

enum AppScreen { players, collections, packDetail, newCard, newPack, setup, play }

class _PackBag {
  _PackBag({required this.id, required this.cards});
  final String id;
  final List<QueuedCard> cards;
}

/// Contenedor único de estado global de la app (equivalente al `Component`
/// del prototipo HTML): pantalla activa, jugadores, colecciones, partida en
/// curso y snapshots de normal/break.
class GameShell extends StatefulWidget {
  const GameShell({super.key, required this.userId, this.ratingService});

  /// Id de la cuenta actualmente autenticada (`AuthGate` solo construye
  /// `GameShell` cuando hay sesión, así que esto siempre viene de un
  /// usuario real). Se usa para que el estado local (jugadores, colecciones
  /// creadas/instaladas) se guarde por cuenta — ver `_storageKey` — y no se
  /// filtre entre distintas cuentas que usan el mismo dispositivo.
  final String userId;

  /// Inyectable para tests; en la app real usa el `RatingService()` por
  /// defecto (evita construirlo antes de tiempo — ver
  /// `_GameShellState._ratingService` — para no tocar `Supabase.instance`
  /// en tests que no inicializan Supabase).
  final RatingService? ratingService;

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell> {
  /// Clave de SharedPreferences por cuenta: antes era una constante global
  /// compartida por todo el dispositivo, así que cambiar de cuenta dejaba
  /// ver los jugadores/colecciones locales de la cuenta anterior. Cada
  /// usuario ahora tiene su propio balde de estado guardado.
  String get _storageKey => 'pcg_flutter_state_v2_${widget.userId}';
  static const _ruleCancellationThreshold = 40;
  final math.Random _random = math.Random();
  late final RatingService _ratingService = widget.ratingService ?? RatingService();

  bool _loaded = false;
  AppScreen _screen = AppScreen.players;
  List<Player> _players = <Player>[];
  List<CollectionPack> _packs = <CollectionPack>[];
  String? _activePackId;

  GameMode _gameMode = GameMode.normal;
  GameStateSnapshot? _normalGameState;
  GameStateSnapshot? _breakGameState;

  List<QueuedCard> _deck = <QueuedCard>[];
  QueuedCard? _currentCard;
  String _currentText = '';
  List<String> _currentNames = <String>[];
  List<String> _recentPlayerIds = <String>[];

  /// Regla en pie de una colección con [CollectionPack.ruleMechanic] (p. ej.
  /// "REGLAS") y cuántas cartas han salido desde que se activó.
  QueuedCard? _activeRule;
  int _drawsSinceRuleActivated = 0;

  /// Ids de packs de los que salió al menos una carta durante la partida en
  /// curso (normal + break combinados, ya que alternar entre modos es la
  /// misma "partida"). Se usa al terminar para saber a qué colecciones
  /// descargadas del marketplace ofrecer calificar (ver
  /// [_maybePromptRatings]). Se reinicia en cada [_startGame].
  final Set<String> _packIdsSeenThisSession = {};

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    debugPrint(
      '[GameShell] userId=${widget.userId} storageKey=$_storageKey '
      'raw=${raw == null ? "null" : "${raw.length} chars"}',
    );
    var loadedFromStorage = false;
    var breakDefaultsMigrated = false;
    var categoriesMigrated = false;

    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final decodedPacks = (decoded['packs'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(CollectionPack.fromJson)
              .toList();
          // `_players` SOLO se toma del storage cuando también hay colecciones
          // guardadas válidas (`loadedFromStorage`) — antes se asignaba apenas
          // `raw != null`, sin importar si `decodedPacks` resultaba vacío. Con
          // eso, si el blob guardado tenía colecciones vacías (dato corrupto o
          // caso límite) por algún motivo, los jugadores de ESE MISMO blob
          // sobrevivían mientras las colecciones se re-sembraban desde cero
          // más abajo — quedaban desincronizados entre sí en vez de
          // reiniciarse juntos como una sola unidad de estado por cuenta.
          loadedFromStorage = decodedPacks.isNotEmpty;
          if (loadedFromStorage) {
            _packs = decodedPacks;
            _players = (decoded['players'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .map(Player.fromJson)
                .toList();
            breakDefaultsMigrated = decoded['breakDefaultsMigrated'] as bool? ?? false;
            categoriesMigrated = decoded['categoriesMigrated'] as bool? ?? false;
          }
        }
      } catch (_) {
        // Estado corrupto: se ignora y se recarga desde las colecciones por defecto.
      }
    }

    if (!loadedFromStorage) {
      // Cuenta sin estado guardado todavía (o con datos corruptos/inválidos):
      // arranca 100% limpia — sin jugadores (`_players` ya es `<Player>[]`
      // por default) y con las colecciones de fábrica.
      final parsed = await _loadDefaultCollections();
      _packs = [...(parsed.isNotEmpty ? parsed : _seedPacks()), _reglasPack()];
    } else {
      if (!_packs.any((p) => p.ruleMechanic)) {
        // Migración: partidas guardadas antes de que existiera REGLAS.
        _packs = [..._packs, _reglasPack()];
      }
      if (!breakDefaultsMigrated) {
        // Migración: restaura el break por defecto de CHISMOSEO/DEBATIENDO en
        // estados guardados antes de que el botón de break existiera.
        _packs = _packs
            .map((p) => p.isDefault && _defaultBreakSelected(p.name) && !p.breakSelected
                ? p.copyWith(breakSelected: true)
                : p)
            .toList();
      }
      if (!categoriesMigrated) {
        // Migración: asigna la categoría por defecto a colecciones de
        // fábrica (o REGLAS, vía `ruleMechanic` ya que no es `isDefault`)
        // guardadas antes de que existiera `categoryId` (las colecciones
        // descargadas del marketplace y las creadas por el usuario no se
        // tocan acá: las primeras ya traen su categoría real desde el
        // servidor, las segundas no tienen un mapeo por nombre).
        _packs = _packs
            .map((p) => (p.isDefault || p.ruleMechanic) && p.categoryId == null
                ? p.copyWith(categoryId: _defaultCategoryIdFor(p.name))
                : p)
            .toList();
      }
    }

    debugPrint(
      '[GameShell] userId=${widget.userId} listo: '
      '${_players.length} jugadores, ${_packs.length} colecciones '
      '(${_packs.where((p) => !p.isDefault && !p.ruleMechanic).length} creadas por el usuario)',
    );
    if (!mounted) return;
    setState(() => _loaded = true);
    unawaited(_persist());
  }

  Future<List<CollectionPack>> _loadDefaultCollections() async {
    try {
      final text = await rootBundle.loadString('assets/coleccion.md');
      return _parseDefaultCollections(text);
    } catch (_) {
      return const [];
    }
  }

  List<CollectionPack> _parseDefaultCollections(String text) {
    final packs = <CollectionPack>[];
    String? currentName;
    List<PackCard>? currentCards;
    int? currentCategoryId;

    void commit() {
      final name = currentName;
      final cards = currentCards;
      if (name != null && cards != null && cards.isNotEmpty) {
        packs.add(CollectionPack(
          id: _uid(),
          name: name,
          description: _defaultPackDescription(name),
          selected: true,
          breakSelected: _defaultBreakSelected(name),
          isDefault: true,
          cards: cards,
          // Preferí la categoría explícita del asset ("- **Categoría: slug**",
          // ver `_categorySlugToId`); si falta (asset viejo o colección nueva
          // sin esa línea todavía), cae al mapeo por nombre de siempre.
          categoryId: currentCategoryId ?? _defaultCategoryIdFor(name),
        ));
      }
    }

    final headingRe = RegExp(r'^- \*\*Colección:\s*(.+?)\*\*\s*$');
    final categoryRe = RegExp(r'^- \*\*Categoría:\s*(.+?)\*\*\s*$');
    final itemRe = RegExp(r'^-\s*(.+?)\s*$');

    for (final line in text.split(RegExp(r'\r?\n'))) {
      final heading = headingRe.firstMatch(line);
      if (heading != null) {
        commit();
        currentName = _normalizeCollectionName(heading.group(1)!.trim());
        currentCards = <PackCard>[];
        currentCategoryId = null;
        continue;
      }

      final cardsInProgress = currentCards;
      if (cardsInProgress == null) continue;

      // Se revisa ANTES que itemRe: "- **Categoría: x**" también matchea el
      // regex de cartas (cualquier línea que empiece con "- "), así que si no
      // se intercepta acá se colaría como una carta más con el texto
      // "**Categoría: x**".
      final category = categoryRe.firstMatch(line);
      if (category != null) {
        currentCategoryId = _categorySlugToId(category.group(1)!.trim());
        continue;
      }

      final item = itemRe.firstMatch(line);
      if (item == null) continue;
      final value = item.group(1)!.trim();
      if (value.isEmpty) continue;
      cardsInProgress.add(PackCard(id: _uid(), text: value, isDefault: true));
    }

    commit();
    return packs;
  }

  /// Traduce el slug legible de "- **Categoría: slug**" en `coleccion.md` al
  /// id real de `categories` (mismo catálogo que usa el marketplace: ver
  /// `_defaultCategoryIdFor`). `null` si el slug no existe en el catálogo
  /// (typo en el asset) — la colección queda sin categoría en vez de romper
  /// el parseo completo.
  int? _categorySlugToId(String slug) {
    const idBySlug = {
      'fiesta_bebida': 1,
      'reto': 2,
      'pregunta_votacion': 3,
      'romantico_parejas': 4,
      'humor': 5,
      'confesiones': 6,
      'entre_jugadores': 7,
    };
    return idBySlug[slug.toLowerCase()];
  }

  String _normalizeCollectionName(String name) {
    return name.toUpperCase() == 'CHISMOSE' ? 'CHISMOSEO' : name;
  }

  String _defaultPackDescription(String name) {
    const descriptions = {
      '¿CUAL DE MIS AMIGO?':
          'Preguntas de voto grupal para decidir quién encaja mejor con cada situación.',
      'YO NUNCA NUNCA': 'Confesiones para decir lo que nunca has hecho y repartir tragos.',
      'RETOS': 'Pruebas rápidas, castigos y desafíos para sacar al grupo de la zona cómoda.',
      'RITMO A GO GO': 'Dinámicas de ritmo, palabras y categorías para responder en cadena.',
      'DEBATIENDO': 'Temas para discutir, votar gustos y elegir lo más absurdo del grupo.',
      'CHISMOSEO': 'Cartas para contar anécdotas, chismes, celos y confesiones del grupo.',
    };
    return descriptions[name.toUpperCase()] ?? 'Colección predeterminada lista para jugar.';
  }

  bool _defaultBreakSelected(String name) {
    const breakByDefault = {'CHISMOSEO', 'DEBATIENDO'};
    return breakByDefault.contains(name.toUpperCase());
  }

  /// Categoría por defecto para las colecciones de fábrica (incluida
  /// REGLAS), usando el mismo catálogo fijo de `categories` que el
  /// marketplace (ids confirmados contra la tabla real vía
  /// `supabase db query --linked`: 1=fiesta_bebida, 2=reto,
  /// 3=pregunta_votacion, 4=romantico_parejas, 5=humor, 6=confesiones,
  /// 7=entre_jugadores). Las colecciones creadas por el usuario quedan sin
  /// categoría (`null`): no hay un mapeo razonable por nombre para ellas.
  ///
  /// Mapeo revisado carta por carta contra `assets/coleccion.md` (no solo
  /// por el nombre): YO NUNCA NUNCA va a Confesiones porque cada carta es un
  /// prompt confesional ("yo nunca he hecho X") — la propia descripción del
  /// pack ya dice "Confesiones para decir lo que nunca has hecho...". Se
  /// consideró Confesiones para DEBATIENDO, pero su contenido real ("Top X",
  /// "¿Es mejor A o B?", dilemas hipotéticos) es debate/ranking puro, sin
  /// ninguna carta confesional — se mantiene en Preguntas y votación.
  int? _defaultCategoryIdFor(String name) {
    const defaultCategoryIdByName = {
      '¿CUAL DE MIS AMIGO?': 3, // pregunta_votacion
      'YO NUNCA NUNCA': 6, // confesiones
      'RETOS': 2, // reto
      'RITMO A GO GO': 7, // entre_jugadores
      'DEBATIENDO': 3, // pregunta_votacion
      'CHISMOSEO': 6, // confesiones
      'REGLAS': 2, // reto
    };
    return defaultCategoryIdByName[name.toUpperCase()];
  }

  List<CollectionPack> _seedPacks() {
    CollectionPack pack(String id, String name, String description, bool breakSelected, List<String> cards) {
      return CollectionPack(
        id: id,
        name: name,
        description: description,
        selected: true,
        breakSelected: breakSelected,
        isDefault: true,
        cards: cards.map((text) => PackCard(id: _uid(), text: text, isDefault: true)).toList(),
        categoryId: _defaultCategoryIdFor(name),
      );
    }

    return [
      pack('amigo', '¿CUAL DE MIS AMIGO?',
          'Preguntas de voto grupal para decidir quién encaja mejor con cada situación.', false, [
        '¿Quién es el más probable de llegar tarde a todo?',
        '¿Quién sería el mejor compañero para un plan improvisado?',
        '¿Quién sabe guardar mejor un secreto?',
      ]),
      pack('never', 'YO NUNCA NUNCA', 'Confesiones para decir lo que nunca has hecho y repartir tragos.', false, [
        'Yo nunca nunca he mandado un mensaje y me he arrepentido al segundo.',
        'Yo nunca nunca he fingido saber una canción completa.',
        'Yo nunca nunca he stalkeado a alguien en secreto.',
      ]),
      pack('reto', 'RETOS', 'Pruebas rápidas, castigos y desafíos para sacar al grupo de la zona cómoda.', false, [
        'Haz una mini coreografía de 10 segundos sin repetir un movimiento.',
        'Imita a otro jugador hasta que alguien lo adivine.',
        'Habla con voz de presentador durante tres rondas.',
      ]),
      pack('ritmo', 'RITMO A GO GO', 'Dinámicas de ritmo, palabras y categorías para responder en cadena.', false, [
        'Aplaude la secuencia y súmale un paso nuevo.',
        'Di tres palabras que rimen con la última carta.',
        'Marca un patrón con la mesa y que otro lo repita.',
      ]),
      pack('debatiendo', 'DEBATIENDO', 'Temas para discutir, votar gustos y elegir lo más absurdo del grupo.', true, [
        '¿Es peor llegar tarde o cancelar a último minuto?',
        '¿Qué te delata más: la risa o la cara de poker?',
        'Defiende la peor decisión posible como si fuera brillante.',
      ]),
      pack('chismeoseo', 'CHISMOSEO', 'Cartas para contar anécdotas, chismes, celos y confesiones del grupo.', true, [
        'Cuenta la anécdota más absurda del grupo sin decir nombres.',
        '¿Cuál fue el rumor más ridículo que escuchaste?',
        '¿Quién sería el peor secreto guardián del grupo?',
      ]),
    ];
  }

  /// Colección especial de reglas: cada regla queda "en pie" al salir y
  /// bloquea a las demás cartas de esta colección hasta que sale su propia
  /// carta de anulación, unas [_ruleCancellationThreshold] cartas después.
  /// Editable por el usuario (no es `isDefault`).
  CollectionPack _reglasPack() {
    const rules = [
      (
        name: 'Avión',
        text:
            'Cada vez que se escuche un avión debes cerrar el puño y levantar el índice y el meñique. El último en hacerlo toma un trago.',
      ),
      (
        name: 'Espejo',
        text:
            'Formen parejas: a partir de ahora todos los castigos que cumpla tu pareja también te afectarán a ti. Si son impares, el que quede solo reparte un trago cada vez que pierda.',
      ),
      (
        name: 'Nombres',
        text: 'Elige un apodo para cada persona en la sala, incluyéndote. El que no llame por los apodos toma un trago.',
      ),
      (
        name: 'Censura',
        text: 'Toda grosería queda baneada. Toma un trago por cada una que se te escape.',
      ),
      (
        name: 'Impuesto',
        text:
            'Cada jugador en su turno tiene que pagar un impuesto de trago en un vaso central. El que derrama el vaso lo toma hasta donde el grupo diga.',
      ),
    ];

    final cards = <PackCard>[];
    for (final rule in rules) {
      final ruleId = _uid();
      cards.add(PackCard(id: ruleId, text: '${rule.name}: ${rule.text}'));
      cards.add(PackCard(
        id: _uid(),
        text: 'La regla "${rule.name}" ya no será efectiva.',
        isRuleCancellation: true,
        cancelsCardId: ruleId,
      ));
    }

    return CollectionPack(
      id: 'reglas',
      name: 'REGLAS',
      description: 'Cada regla que sale queda en pie hasta que aparece su carta de anulación, '
          'unas $_ruleCancellationThreshold cartas después. Mientras tanto no puede salir otra regla.',
      selected: true,
      breakSelected: false,
      isDefault: false,
      ruleMechanic: true,
      cards: cards,
      categoryId: _defaultCategoryIdFor('REGLAS'),
    );
  }

  Map<String, dynamic> _encodeState() => {
        'players': _players.map((p) => p.toJson()).toList(),
        'packs': _packs.map((p) => p.toJson()).toList(),
        'breakDefaultsMigrated': true,
        'categoriesMigrated': true,
      };

  Future<void> _persist() async {
    if (!_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_encodeState()));
  }

  int _uidCounter = 0;

  String _uid() => '${DateTime.now().microsecondsSinceEpoch}-${_uidCounter++}';

  String _cleanText(String text) {
    return text
        .replaceAll(RegExp(r'\{jugador\d+\}', caseSensitive: false), '')
        .replaceAll(RegExp(r'-+>'), '')
        .replaceAll('→', '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  // --- Navegación -----------------------------------------------------

  void _goPlayers() => setState(() => _screen = AppScreen.players);
  void _goCollections() => setState(() => _screen = AppScreen.collections);
  void _goSetup() => setState(() => _screen = AppScreen.setup);

  void _openPack(String id) => setState(() {
        _activePackId = id;
        _screen = AppScreen.packDetail;
      });

  void _openNewCardForm() => setState(() => _screen = AppScreen.newCard);
  void _goBackFromNewCard() => setState(() => _screen = AppScreen.packDetail);

  void _openNewPackForm() => setState(() => _screen = AppScreen.newPack);

  // --- Jugadores --------------------------------------------------------

  void _addPlayer(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    setState(() => _players = [..._players, Player(id: _uid(), name: trimmed)]);
    unawaited(_persist());
  }

  void _removePlayer(String id) {
    setState(() => _players = _players.where((p) => p.id != id).toList());
    unawaited(_persist());
  }

  // --- Colecciones --------------------------------------------------------

  void _toggleSelected(String id) {
    setState(() {
      _packs = _packs.map((p) => p.id == id ? p.copyWith(selected: !p.selected) : p).toList();
    });
    unawaited(_persist());
  }

  void _toggleBreakSelected(String id) {
    setState(() {
      _packs = _packs.map((p) => p.id == id ? p.copyWith(breakSelected: !p.breakSelected) : p).toList();
    });
    unawaited(_persist());
  }

  void _deletePack(String id) {
    setState(() {
      _packs = _packs.where((p) => p.id != id).toList();
      if (_activePackId == id) _activePackId = null;
    });
    unawaited(_persist());
  }

  void _createPack({
    required String name,
    required String description,
    Uint8List? coverImageBytes,
    bool breakSelected = false,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;
    final pack = CollectionPack(
      id: _uid(),
      name: trimmedName,
      description: description.trim(),
      coverImageBytes: coverImageBytes,
      selected: true,
      breakSelected: breakSelected,
      isDefault: false,
      cards: const [],
    );
    setState(() {
      _packs = [..._packs, pack];
      _activePackId = pack.id;
      _screen = AppScreen.packDetail;
    });
    unawaited(_persist());
  }

  /// Convierte una colección descargada del marketplace
  /// ([MarketplaceCollectionDetail], con ids de servidor) al modelo local
  /// (`CollectionPack`/`PackCard`, con ids locales generados por [_uid]) y la
  /// agrega al estado, igual que [_createPack]. Los ids de servidor NUNCA se
  /// reusan localmente (podrían chocar con ids ya generados acá), así que se
  /// remapea `cancelsCardId` a través de [_uid] nuevos, igual que se hizo al
  /// revés en `MarketplaceService.publishCollection`.
  void _addDownloadedPack(MarketplaceCollectionDetail detail, Uint8List? coverImageBytes) {
    final serverToLocalCardId = <String, String>{
      for (final card in detail.cards) card.id: _uid(),
    };

    final cards = detail.cards.map((card) {
      return PackCard(
        id: serverToLocalCardId[card.id]!,
        text: card.text,
        type: cardTypeFromString(card.type),
        mode: cardModeFromString(card.mode),
        slots: card.slots,
        active: true,
        isDefault: false,
        isRuleCancellation: card.isRuleCancellation,
        cancelsCardId: card.cancelsCardId != null ? serverToLocalCardId[card.cancelsCardId] : null,
      );
    }).toList();

    final pack = CollectionPack(
      id: _uid(),
      name: detail.name,
      description: detail.description,
      coverImageBytes: coverImageBytes,
      selected: true,
      breakSelected: false,
      isDefault: false,
      cards: cards,
      // Vincula la colección local con su fila remota, para poder ofrecer
      // calificarla al terminar una partida que la haya usado (ver
      // _maybePromptRatings) — las de fábrica/creadas localmente no tienen esto.
      marketplaceCollectionId: detail.id,
      // Dueño real de la fila remota (puede ser otra cuenta, o la propia si
      // el usuario descarga su propia publicación) — ver doc de
      // `CollectionPack.marketplaceOwnerId`.
      marketplaceOwnerId: detail.ownerId,
      // Categoría/idioma/rating reales de la fila remota, para que el
      // filtro de CollectionsScreen y el badge informativo de rating
      // funcionen también sobre colecciones descargadas.
      categoryId: detail.categoryId,
      language: detail.language,
      ratingAvg: detail.ratingAvg,
    );

    setState(() {
      _packs = [..._packs, pack];
      _screen = AppScreen.collections;
    });
    unawaited(_persist());
  }

  // --- Cartas --------------------------------------------------------

  void _toggleCardActive(String cardId) {
    setState(() {
      _packs = _packs.map((p) {
        if (p.id != _activePackId) return p;
        return p.copyWith(cards: p.cards.map((c) => c.id == cardId ? c.copyWith(active: !c.active) : c).toList());
      }).toList();
    });
    unawaited(_persist());
  }

  void _deleteCard(String cardId) {
    setState(() {
      _packs = _packs.map((p) {
        if (p.id != _activePackId) return p;
        final target = p.cards.where((c) => c.id == cardId).firstOrNull;
        if (target == null) return p;
        // Las cartas de regla y su anulación están ligadas: se borran juntas.
        final linkedId = target.isRuleCancellation
            ? target.cancelsCardId
            : p.cards.where((c) => c.cancelsCardId == cardId).firstOrNull?.id;
        return p.copyWith(cards: p.cards.where((c) => c.id != cardId && c.id != linkedId).toList());
      }).toList();
    });
    unawaited(_persist());
  }

  /// Guarda el id de `marketplace_collections` recién creado en el pack
  /// local correspondiente (ver `PackDetailScreen.onPublished`), para que
  /// `_canPublish` de esa pantalla bloquee una segunda publicación de la
  /// misma colección.
  void _onCollectionPublished(String localPackId, String marketplaceCollectionId) {
    setState(() {
      _packs = _packs.map((p) {
        if (p.id != localPackId) return p;
        // El dueño es siempre el propio usuario: publicar solo puede hacerse
        // sobre colecciones locales propias.
        return p.copyWith(marketplaceCollectionId: marketplaceCollectionId, marketplaceOwnerId: widget.userId);
      }).toList();
    });
    unawaited(_persist());
  }

  /// Contraparte de [_onCollectionPublished]: se llama cuando el usuario
  /// borra su colección del marketplace desde `PackDetailScreen` (ver
  /// `MarketplaceService.deleteCollection`). La colección local sigue
  /// existiendo tal cual, solo deja de estar vinculada/publicada.
  void _onCollectionUnpublished(String localPackId) {
    setState(() {
      _packs = _packs.map((p) => p.id == localPackId ? p.unpublishFromMarketplace() : p).toList();
    });
    unawaited(_persist());
  }

  /// Misma idea que [_onCollectionUnpublished], pero para cuando el borrado
  /// se dispara desde `MarketplaceScreen`/`MarketplaceDetailScreen` (que solo
  /// conocen el id REMOTO de `marketplace_collections`, no el id local del
  /// pack) — busca por [marketplaceCollectionId] en vez de por id local. Si
  /// esta cuenta no tiene esa colección descargada/publicada localmente, no
  /// hace nada (no es un error: es normal borrar una publicación sin tenerla
  /// instalada en este mismo dispositivo).
  void _onMarketplaceCollectionDeleted(String marketplaceCollectionId) {
    setState(() {
      _packs = _packs
          .map((p) => p.marketplaceCollectionId == marketplaceCollectionId ? p.unpublishFromMarketplace() : p)
          .toList();
    });
    unawaited(_persist());
  }

  void _saveCard({required String text, required CardType type, String? ruleName}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final targetPack = _findPack(_activePackId);
    final List<PackCard> newCards;
    if (targetPack != null && targetPack.ruleMechanic) {
      final name = (ruleName ?? '').trim();
      if (name.isEmpty) return;
      final ruleId = _uid();
      newCards = [
        PackCard(id: ruleId, text: '$name: $trimmed'),
        PackCard(
          id: _uid(),
          text: 'La regla "$name" ya no será efectiva.',
          isRuleCancellation: true,
          cancelsCardId: ruleId,
        ),
      ];
    } else {
      newCards = [PackCard(id: _uid(), text: trimmed, type: type, mode: CardMode.nunca, slots: 2, active: true)];
    }

    setState(() {
      _packs = _packs.map((p) => p.id == _activePackId ? p.copyWith(cards: [...p.cards, ...newCards]) : p).toList();
      _screen = AppScreen.packDetail;
    });
    unawaited(_persist());
  }

  // --- Algoritmo de mazo -----------------------------------------------

  List<QueuedCard> _buildDeck(GameMode mode, {String? previousPackId, String? excludeRulePackId}) {
    final useBreak = mode == GameMode.breakMode;
    final bag = <_PackBag>[];

    for (final pack in _packs) {
      // Las colecciones marcadas para break quedan reservadas a ese modo: en
      // partida normal no aparecen aunque también estén "activas".
      final isSelected = useBreak ? pack.breakSelected : (pack.selected && !pack.breakSelected);
      if (!isSelected) continue;
      // Mientras una regla de esta colección siga en pie, no puede salir otra.
      if (excludeRulePackId != null && pack.id == excludeRulePackId) continue;
      // Las cartas de anulación nunca salen por azar: solo se fuerzan cuando
      // toca anular la regla activa (ver _pullNextCard).
      final activeCards = pack.cards.where((c) => c.active && !c.isRuleCancellation).toList();
      if (activeCards.isEmpty) continue;
      bag.add(_PackBag(
        id: pack.id,
        cards: activeCards
            .map((c) => QueuedCard(
                  packId: pack.id,
                  packName: pack.name,
                  cardId: c.id,
                  text: c.text,
                  type: c.type,
                  mode: c.mode,
                  slots: c.slots,
                ))
            .toList(),
      ));
    }

    final deck = <QueuedCard>[];
    String? lastPackId = previousPackId;

    while (bag.any((p) => p.cards.isNotEmpty)) {
      var candidates = bag.where((p) => p.cards.isNotEmpty && p.id != lastPackId).toList();
      if (candidates.isEmpty) {
        candidates = bag.where((p) => p.cards.isNotEmpty).toList();
      }
      if (candidates.isEmpty) break;

      final totalWeight = candidates.fold<int>(0, (sum, p) => sum + p.cards.length);
      var roll = _random.nextDouble() * totalWeight;
      var chosen = candidates.first;
      for (final p in candidates) {
        roll -= p.cards.length;
        if (roll < 0) {
          chosen = p;
          break;
        }
      }

      final cardIndex = _random.nextInt(chosen.cards.length);
      final card = chosen.cards.removeAt(cardIndex);
      deck.add(card);
      lastPackId = chosen.id;
    }

    return deck;
  }

  List<Player> _pickPlayers(int n) {
    final pool = [..._players];
    const avoid = 0.7;
    final picks = <Player>[];

    for (var i = 0; i < n && pool.isNotEmpty; i++) {
      final weights = pool.map((p) {
        final idx = _recentPlayerIds.indexOf(p.id);
        if (idx == 0) return math.max(0.05, 1 - avoid);
        if (idx == 1) return math.max(0.2, 1 - avoid * 0.7);
        if (idx == 2) return math.max(0.4, 1 - avoid * 0.45);
        return 1.0;
      }).toList();

      final total = weights.fold<double>(0, (a, b) => a + b);
      var r = _random.nextDouble() * total;
      var chosenIndex = 0;
      var acc = 0.0;
      for (var j = 0; j < weights.length; j++) {
        acc += weights[j];
        if (r <= acc) {
          chosenIndex = j;
          break;
        }
      }
      picks.add(pool[chosenIndex]);
      pool.removeAt(chosenIndex);
    }

    return picks;
  }

  ({String text, List<String> names}) _resolveCard(QueuedCard ref) {
    var names = <String>[];
    if (ref.type == CardType.players && _players.isNotEmpty) {
      final n = math.min(ref.slots, _players.length);
      final picks = _pickPlayers(n);
      names = picks.map((p) => p.name).toList();
      final newRecent = [...picks.map((p) => p.id), ..._recentPlayerIds];
      final dedup = <String>[];
      for (final id in newRecent) {
        if (!dedup.contains(id)) dedup.add(id);
      }
      _recentPlayerIds = dedup.take(4).toList();
    }
    return (text: _cleanText(ref.text), names: names);
  }

  GameStateSnapshot _captureGameState() {
    return GameStateSnapshot(
      deck: List.of(_deck),
      currentCard: _currentCard,
      currentText: _currentText,
      currentNames: List.of(_currentNames),
      recentPlayerIds: List.of(_recentPlayerIds),
      activeRule: _activeRule,
      drawsSinceRuleActivated: _drawsSinceRuleActivated,
    );
  }

  void _applySnapshot(GameStateSnapshot snap, GameMode mode) {
    _gameMode = mode;
    _deck = List.of(snap.deck);
    _currentCard = snap.currentCard;
    _currentText = snap.currentText;
    _currentNames = List.of(snap.currentNames);
    _recentPlayerIds = List.of(snap.recentPlayerIds);
    _activeRule = snap.activeRule;
    _drawsSinceRuleActivated = snap.drawsSinceRuleActivated;
  }

  /// Saca la siguiente carta respetando la mecánica de reglas: si hay una
  /// regla en pie y ya pasaron [_ruleCancellationThreshold] cartas, fuerza su
  /// carta de anulación (sin tocar el mazo); si no, saca del mazo con
  /// normalidad, excluyendo del reparto la colección de la regla activa hasta
  /// que se anule, y activa una regla nueva si sale una.
  ({QueuedCard? card, List<QueuedCard> deck, QueuedCard? activeRule, int drawsSinceActivated}) _pullNextCard({
    required GameMode mode,
    required List<QueuedCard> deck,
    required QueuedCard? activeRule,
    required int drawsSinceActivated,
    String? previousPackId,
  }) {
    var workingDeck = deck;
    var rule = activeRule;
    var counter = drawsSinceActivated;

    if (rule != null && counter >= _ruleCancellationThreshold) {
      final pack = _findPack(rule.packId);
      PackCard? cancelCard;
      if (pack != null) {
        for (final candidate in pack.cards) {
          if (candidate.cancelsCardId == rule.cardId) {
            cancelCard = candidate;
            break;
          }
        }
      }
      if (pack != null && cancelCard != null) {
        final forced = QueuedCard(
          packId: pack.id,
          packName: pack.name,
          cardId: cancelCard.id,
          text: cancelCard.text,
          type: cancelCard.type,
          mode: cancelCard.mode,
          slots: cancelCard.slots,
          isRuleCancellation: true,
        );
        return (card: forced, deck: workingDeck, activeRule: null, drawsSinceActivated: 0);
      }
      // No se encontró la carta de anulación (p. ej. el usuario la borró):
      // se libera la regla y seguimos con el flujo normal.
      rule = null;
      counter = 0;
    }

    // El mazo puede haberse barajado ANTES de que esta regla se activara, así
    // que podría traer mezclada otra carta de regla de la misma colección:
    // se descarta en silencio (nunca se muestra) en vez de dejarla colar.
    QueuedCard? next;
    while (true) {
      if (workingDeck.isEmpty) {
        workingDeck = _buildDeck(mode, previousPackId: previousPackId, excludeRulePackId: rule?.packId);
      }
      if (workingDeck.isEmpty) {
        next = null;
        break;
      }
      final popped = workingDeck.removeAt(0);
      if (rule != null) {
        final poppedPack = _findPack(popped.packId);
        if (poppedPack != null && poppedPack.ruleMechanic && !popped.isRuleCancellation) {
          continue;
        }
      }
      next = popped;
      break;
    }

    if (next == null) {
      return (card: null, deck: workingDeck, activeRule: rule, drawsSinceActivated: counter);
    }

    if (rule == null) {
      final sourcePack = _findPack(next.packId);
      if (sourcePack != null && sourcePack.ruleMechanic && !next.isRuleCancellation) {
        return (card: next, deck: workingDeck, activeRule: next, drawsSinceActivated: 0);
      }
      return (card: next, deck: workingDeck, activeRule: null, drawsSinceActivated: 0);
    }

    return (card: next, deck: workingDeck, activeRule: rule, drawsSinceActivated: counter + 1);
  }

  bool get _hasBreakCollections => _packs.any((p) => p.breakSelected && p.cards.any((c) => c.active));

  Color get _playBackground {
    if (_gameMode == GameMode.breakMode) return PcgColors.breakBg;
    if (_currentCard != null && _currentCard!.mode == CardMode.probable) return PcgColors.probableBg;
    return PcgColors.normalBg;
  }

  void _startGame() {
    final result = _pullNextCard(mode: GameMode.normal, deck: const [], activeRule: null, drawsSinceActivated: 0);
    if (result.card == null) return;
    final resolved = _resolveCard(result.card!);
    setState(() {
      _screen = AppScreen.play;
      _gameMode = GameMode.normal;
      _normalGameState = null;
      _breakGameState = null;
      _deck = result.deck;
      _activeRule = result.activeRule;
      _drawsSinceRuleActivated = result.drawsSinceActivated;
      _currentCard = result.card;
      _currentText = resolved.text;
      _currentNames = resolved.names;
      // Partida nueva: reinicia el registro de qué colecciones participaron.
      _packIdsSeenThisSession
        ..clear()
        ..add(result.card!.packId);
    });
  }

  void _enterBreakMode() {
    if (_breakGameState != null) {
      final normalSnapshot = _captureGameState();
      setState(() {
        _applySnapshot(_breakGameState!, GameMode.breakMode);
        _normalGameState = normalSnapshot;
      });
      return;
    }

    final result = _pullNextCard(mode: GameMode.breakMode, deck: const [], activeRule: null, drawsSinceActivated: 0);
    if (result.card == null) return;
    final resolved = _resolveCard(result.card!);
    setState(() {
      _normalGameState = _captureGameState();
      _breakGameState = null;
      _gameMode = GameMode.breakMode;
      _deck = result.deck;
      _activeRule = result.activeRule;
      _drawsSinceRuleActivated = result.drawsSinceActivated;
      _currentCard = result.card;
      _currentText = resolved.text;
      _currentNames = resolved.names;
      _packIdsSeenThisSession.add(result.card!.packId);
    });
  }

  void _continueNormalMode() {
    if (_normalGameState != null) {
      final breakSnapshot = _captureGameState();
      setState(() {
        _applySnapshot(_normalGameState!, GameMode.normal);
        _breakGameState = breakSnapshot;
      });
      return;
    }

    final result = _pullNextCard(mode: GameMode.normal, deck: const [], activeRule: null, drawsSinceActivated: 0);
    if (result.card == null) return;
    final resolved = _resolveCard(result.card!);
    setState(() {
      _gameMode = GameMode.normal;
      _deck = result.deck;
      _activeRule = result.activeRule;
      _drawsSinceRuleActivated = result.drawsSinceActivated;
      _currentCard = result.card;
      _currentText = resolved.text;
      _currentNames = resolved.names;
      _packIdsSeenThisSession.add(result.card!.packId);
    });
  }

  void _toggleBreakMode() {
    if (_gameMode == GameMode.breakMode) {
      _continueNormalMode();
    } else {
      _enterBreakMode();
    }
  }

  void _nextCard() {
    final result = _pullNextCard(
      mode: _gameMode,
      deck: _deck,
      activeRule: _activeRule,
      drawsSinceActivated: _drawsSinceRuleActivated,
      previousPackId: _currentCard?.packId,
    );
    if (result.card == null) {
      setState(() => _screen = AppScreen.collections);
      unawaited(_maybePromptRatings());
      return;
    }
    final resolved = _resolveCard(result.card!);
    setState(() {
      _deck = result.deck;
      _activeRule = result.activeRule;
      _drawsSinceRuleActivated = result.drawsSinceActivated;
      _currentCard = result.card;
      _currentText = resolved.text;
      _currentNames = resolved.names;
      _packIdsSeenThisSession.add(result.card!.packId);
    });
  }

  void _endGame() {
    setState(() => _screen = AppScreen.collections);
    unawaited(_maybePromptRatings());
  }

  /// Al terminar una partida (mazo agotado o "Salir"), ofrece calificar —una
  /// colección a la vez, secuencialmente— cualquier colección descargada del
  /// marketplace (`marketplaceCollectionId != null`) que haya participado.
  /// Las de fábrica y las creadas localmente no tienen ese id, así que nunca
  /// se les ofrece calificar. Tampoco se ofrece calificar una colección
  /// publicada por el propio usuario (`marketplaceOwnerId == widget.userId`)
  /// aunque tenga el id vinculado: no tiene sentido que alguien califique su
  /// propia publicación.
  Future<void> _maybePromptRatings() async {
    final packsToRate = _packs
        .where((p) =>
            _packIdsSeenThisSession.contains(p.id) &&
            p.marketplaceCollectionId != null &&
            p.marketplaceOwnerId != widget.userId)
        .toList();
    _packIdsSeenThisSession.clear();

    for (final pack in packsToRate) {
      if (!mounted) return;
      final result = await showRatingDialog(context, collectionName: pack.name);
      if (result == null) continue; // "Ahora no" o cerrado sin elegir.

      if (!mounted) return;
      await _submitRating(pack.marketplaceCollectionId!, result);
    }
  }

  Future<void> _submitRating(String collectionId, RatingResult result) async {
    await requireAuth(context, () async {
      try {
        await _ratingService.upsertRating(
          collectionId: collectionId,
          score: result.score,
          review: result.review,
        );
      } catch (error) {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('No se pudo enviar tu calificación'),
            content: Text(friendlyMarketplaceError(error)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        );
      }
    });
  }

  CollectionPack? _findPack(String? id) {
    if (id == null) return null;
    for (final p in _packs) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const PhoneFrame(
        child: Center(child: CircularProgressIndicator(color: PcgColors.ink)),
      );
    }

    Widget content;
    switch (_screen) {
      case AppScreen.players:
        content = PlayersScreen(
          players: _players,
          onAddPlayer: _addPlayer,
          onRemovePlayer: _removePlayer,
          onNext: _goCollections,
        );
        break;

      case AppScreen.collections:
        content = CollectionsScreen(
          packs: _packs,
          userId: widget.userId,
          onBack: _goPlayers,
          onToggleSelected: _toggleSelected,
          onToggleBreakSelected: _toggleBreakSelected,
          onOpenPack: _openPack,
          onDeletePack: _deletePack,
          onNewPack: _openNewPackForm,
          onStartGame: _goSetup,
          onDownloadPack: _addDownloadedPack,
          onMarketplaceCollectionDeleted: _onMarketplaceCollectionDeleted,
        );
        break;

      case AppScreen.packDetail:
        final pack = _findPack(_activePackId);
        if (pack == null) {
          content = CollectionsScreen(
            packs: _packs,
            userId: widget.userId,
            onBack: _goPlayers,
            onToggleSelected: _toggleSelected,
            onToggleBreakSelected: _toggleBreakSelected,
            onOpenPack: _openPack,
            onDeletePack: _deletePack,
            onNewPack: _openNewPackForm,
            onStartGame: _goSetup,
            onDownloadPack: _addDownloadedPack,
            onMarketplaceCollectionDeleted: _onMarketplaceCollectionDeleted,
          );
        } else {
          content = PackDetailScreen(
            pack: pack,
            userId: widget.userId,
            onBack: _goCollections,
            onToggleCard: _toggleCardActive,
            onDeleteCard: _deleteCard,
            onAddCard: _openNewCardForm,
            onPublished: _onCollectionPublished,
            onUnpublished: _onCollectionUnpublished,
          );
        }
        break;

      case AppScreen.newCard:
        content = NewCardScreen(
          onBack: _goBackFromNewCard,
          onSave: _saveCard,
          isRuleCollection: _findPack(_activePackId)?.ruleMechanic ?? false,
        );
        break;

      case AppScreen.newPack:
        content = NewPackScreen(
          onBack: _goCollections,
          onSave: (name, description, coverBytes, breakSelected) => _createPack(
            name: name,
            description: description,
            coverImageBytes: coverBytes,
            breakSelected: breakSelected,
          ),
        );
        break;

      case AppScreen.setup:
        content = SetupScreen(
          packs: _packs,
          playerCount: _players.length,
          onBack: _goCollections,
          onStart: _startGame,
        );
        break;

      case AppScreen.play:
        content = PlayScreen(
          currentPackName: _findPack(_currentCard?.packId)?.name,
          currentCardText: _currentText,
          currentNames: _currentNames,
          gameMode: _gameMode,
          background: _playBackground,
          breakButtonDisabled: _gameMode == GameMode.normal && !_hasBreakCollections,
          onNextCard: _nextCard,
          onToggleBreakMode: _toggleBreakMode,
          onEndGame: _endGame,
        );
        break;
    }

    return PhoneFrame(child: content);
  }
}
