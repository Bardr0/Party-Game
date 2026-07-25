import 'dart:convert';
import 'dart:typed_data';

enum CardType { general, players }

enum CardMode { nunca, probable }

enum GameMode { normal, breakMode }

CardType cardTypeFromString(String? value) => value == 'players' ? CardType.players : CardType.general;

CardMode cardModeFromString(String? value) => value == 'probable' ? CardMode.probable : CardMode.nunca;

class Player {
  Player({required this.id, required this.name});

  final String id;
  final String name;

  factory Player.fromJson(Map<String, dynamic> json) {
    return Player(id: json['id'] as String? ?? '', name: json['name'] as String? ?? '');
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class PackCard {
  PackCard({
    required this.id,
    required this.text,
    this.type = CardType.general,
    this.mode = CardMode.nunca,
    this.slots = 2,
    this.active = true,
    this.isDefault = false,
    this.isRuleCancellation = false,
    this.cancelsCardId,
  });

  final String id;
  final String text;
  final CardType type;
  final CardMode mode;
  final int slots;
  final bool active;
  final bool isDefault;

  /// Carta de anulación de una regla (colecciones con [CollectionPack.ruleMechanic]):
  /// nunca sale por azar, solo se fuerza cuando toca anular la regla activa.
  final bool isRuleCancellation;

  /// Id de la carta de regla que esta carta anula, si [isRuleCancellation] es true.
  final String? cancelsCardId;

  PackCard copyWith({bool? active}) {
    return PackCard(
      id: id,
      text: text,
      type: type,
      mode: mode,
      slots: slots,
      active: active ?? this.active,
      isDefault: isDefault,
      isRuleCancellation: isRuleCancellation,
      cancelsCardId: cancelsCardId,
    );
  }

  factory PackCard.fromJson(Map<String, dynamic> json) {
    return PackCard(
      id: json['id'] as String? ?? '',
      text: json['text'] as String? ?? '',
      type: cardTypeFromString(json['type'] as String?),
      mode: cardModeFromString(json['mode'] as String?),
      slots: json['slots'] as int? ?? 2,
      active: json['active'] as bool? ?? true,
      isDefault: json['isDefault'] as bool? ?? false,
      isRuleCancellation: json['isRuleCancellation'] as bool? ?? false,
      cancelsCardId: json['cancelsCardId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'type': type == CardType.players ? 'players' : 'general',
        'mode': mode == CardMode.probable ? 'probable' : 'nunca',
        'slots': slots,
        'active': active,
        'isDefault': isDefault,
        'isRuleCancellation': isRuleCancellation,
        'cancelsCardId': cancelsCardId,
      };
}

class CollectionPack {
  CollectionPack({
    required this.id,
    required this.name,
    required this.description,
    this.coverImageBytes,
    required this.selected,
    required this.breakSelected,
    required this.isDefault,
    required this.cards,
    this.ruleMechanic = false,
    this.marketplaceCollectionId,
    this.marketplaceOwnerId,
    this.categoryId,
    this.language = 'es',
    this.ratingAvg,
  });

  final String id;
  final String name;
  final String description;
  final Uint8List? coverImageBytes;
  final bool selected;

  /// Controlado por el botón de break (independiente del check). Determina
  /// si la colección pertenece al menú Break (true) o al menú Activas (false).
  final bool breakSelected;
  final bool isDefault;
  final List<PackCard> cards;

  /// Colecciones de reglas: al salir una carta de regla, queda "en pie" y
  /// bloquea a las demás cartas de regla de esta colección hasta que sale su
  /// carta de anulación correspondiente.
  final bool ruleMechanic;

  /// Id de la fila en `marketplace_collections` si esta colección se
  /// descargó del marketplace (ver `GameShell._addDownloadedPack`); `null`
  /// para colecciones de fábrica o creadas localmente por el propio usuario.
  /// Se usa para saber a qué colecciones ofrecer calificar al terminar una
  /// partida (ver `GameShell._maybePromptRatings`).
  final String? marketplaceCollectionId;

  /// Id de cuenta dueña de la fila de `marketplace_collections` referenciada
  /// por [marketplaceCollectionId] (`null` si esta colección no tiene
  /// vínculo con el marketplace). Al publicar, es el propio usuario; al
  /// descargar, es `MarketplaceCollectionDetail.ownerId` (que puede ser
  /// otra cuenta, o la propia si alguien descarga su propia publicación).
  /// Sirve para no ofrecer calificar (`GameShell._maybePromptRatings`) ni
  /// mostrar el botón de borrar del marketplace (`PackDetailScreen`) sobre
  /// una colección que no es de otra persona.
  final String? marketplaceOwnerId;

  /// Id de `categories` (mismo catálogo fijo que usa el marketplace) para
  /// poder filtrar las colecciones instaladas por categoría en
  /// `CollectionsScreen`. `null` = sin categoría (colecciones creadas por el
  /// usuario, y REGLAS, que no encajan en ninguna categoría del catálogo).
  /// Las de fábrica reciben un valor por defecto (ver
  /// `GameShell._defaultCategoryIdFor`); las descargadas del marketplace
  /// heredan la categoría real de `marketplace_collections.category_id`.
  final int? categoryId;

  /// Código de idioma ('es'/'en', mismo dominio que
  /// `marketplace_collections.language`). Todas las colecciones locales
  /// (fábrica y creadas por el usuario) son 'es' por defecto; las
  /// descargadas del marketplace heredan el idioma real de la fila remota.
  final String language;

  /// `rating_avg` de `marketplace_collections` al momento de la descarga,
  /// solo para colecciones con [marketplaceCollectionId] no nulo — dato
  /// puramente informativo (ver punto 3: no hay "más descargado"/"mejor
  /// puntuado" como filtro local, esos criterios no tienen sentido fuera del
  /// marketplace remoto). `null` para colecciones de fábrica o creadas
  /// localmente.
  final double? ratingAvg;

  CollectionPack copyWith({
    String? name,
    String? description,
    Uint8List? coverImageBytes,
    bool? selected,
    bool? breakSelected,
    List<PackCard>? cards,
    int? categoryId,
    String? marketplaceCollectionId,
    String? marketplaceOwnerId,
  }) {
    return CollectionPack(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      coverImageBytes: coverImageBytes ?? this.coverImageBytes,
      selected: selected ?? this.selected,
      breakSelected: breakSelected ?? this.breakSelected,
      isDefault: isDefault,
      cards: cards ?? this.cards,
      ruleMechanic: ruleMechanic,
      marketplaceCollectionId: marketplaceCollectionId ?? this.marketplaceCollectionId,
      marketplaceOwnerId: marketplaceOwnerId ?? this.marketplaceOwnerId,
      categoryId: categoryId ?? this.categoryId,
      language: language,
      ratingAvg: ratingAvg,
    );
  }

  /// Saca esta colección del marketplace en el modelo local (ver
  /// `PackDetailScreen`/`MarketplaceService.deleteCollection`): a diferencia
  /// de [copyWith] (que no puede volver a `null` un campo ya seteado, ver su
  /// patrón `?? this.campo`), esto limpia explícitamente el vínculo con la
  /// fila remota que se acaba de borrar — la colección local sigue existiendo
  /// y jugándose igual, solo deja de estar publicada/vinculada.
  CollectionPack unpublishFromMarketplace() {
    return CollectionPack(
      id: id,
      name: name,
      description: description,
      coverImageBytes: coverImageBytes,
      selected: selected,
      breakSelected: breakSelected,
      isDefault: isDefault,
      cards: cards,
      ruleMechanic: ruleMechanic,
      marketplaceCollectionId: null,
      marketplaceOwnerId: null,
      categoryId: categoryId,
      language: language,
      ratingAvg: null,
    );
  }

  factory CollectionPack.fromJson(Map<String, dynamic> json) {
    final coverBase64 = json['coverImage'] as String?;
    return CollectionPack(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      coverImageBytes: coverBase64 != null && coverBase64.isNotEmpty ? base64Decode(coverBase64) : null,
      selected: json['selected'] as bool? ?? true,
      breakSelected: json['breakSelected'] as bool? ?? false,
      isDefault: json['isDefault'] as bool? ?? false,
      cards: (json['cards'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PackCard.fromJson)
          .toList(),
      ruleMechanic: json['ruleMechanic'] as bool? ?? false,
      marketplaceCollectionId: json['marketplaceCollectionId'] as String?,
      marketplaceOwnerId: json['marketplaceOwnerId'] as String?,
      categoryId: json['categoryId'] as int?,
      language: json['language'] as String? ?? 'es',
      ratingAvg: (json['ratingAvg'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'coverImage': coverImageBytes != null ? base64Encode(coverImageBytes!) : null,
        'selected': selected,
        'breakSelected': breakSelected,
        'isDefault': isDefault,
        'cards': cards.map((card) => card.toJson()).toList(),
        'ruleMechanic': ruleMechanic,
        'marketplaceCollectionId': marketplaceCollectionId,
        'marketplaceOwnerId': marketplaceOwnerId,
        'categoryId': categoryId,
        'language': language,
        'ratingAvg': ratingAvg,
      };
}

/// Carta ya resuelta dentro del mazo de una partida en curso.
class QueuedCard {
  QueuedCard({
    required this.packId,
    required this.packName,
    required this.cardId,
    required this.text,
    required this.type,
    required this.mode,
    required this.slots,
    this.isRuleCancellation = false,
  });

  final String packId;
  final String packName;
  final String cardId;
  final String text;
  final CardType type;
  final CardMode mode;
  final int slots;
  final bool isRuleCancellation;

  Map<String, dynamic> toJson() => {
        'packId': packId,
        'packName': packName,
        'cardId': cardId,
        'text': text,
        'type': type == CardType.players ? 'players' : 'general',
        'mode': mode == CardMode.probable ? 'probable' : 'nunca',
        'slots': slots,
        'isRuleCancellation': isRuleCancellation,
      };

  factory QueuedCard.fromJson(Map<String, dynamic> json) {
    return QueuedCard(
      packId: json['packId'] as String? ?? '',
      packName: json['packName'] as String? ?? '',
      cardId: json['cardId'] as String? ?? '',
      text: json['text'] as String? ?? '',
      type: cardTypeFromString(json['type'] as String?),
      mode: cardModeFromString(json['mode'] as String?),
      slots: json['slots'] as int? ?? 2,
      isRuleCancellation: json['isRuleCancellation'] as bool? ?? false,
    );
  }
}

/// Snapshot de una partida (normal o break) para poder retomarla tal cual al
/// alternar de modo, igual que `captureGameState`/`restoreGameState` en el JS.
class GameStateSnapshot {
  GameStateSnapshot({
    required this.deck,
    required this.currentCard,
    required this.currentText,
    required this.currentNames,
    required this.recentPlayerIds,
    this.activeRule,
    this.drawsSinceRuleActivated = 0,
  });

  final List<QueuedCard> deck;
  final QueuedCard? currentCard;
  final String currentText;
  final List<String> currentNames;
  final List<String> recentPlayerIds;

  /// Regla en pie (colecciones con [CollectionPack.ruleMechanic]) y cuántas
  /// cartas han salido desde que se activó, para saber cuándo forzar su
  /// carta de anulación.
  final QueuedCard? activeRule;
  final int drawsSinceRuleActivated;
}
