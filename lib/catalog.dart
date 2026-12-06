import 'dart:convert';

import 'package:flutter/services.dart';

enum Language {
  python('Python 3.12', 'assets/catalog/python-3.12.json'),
  java('Java 21', 'assets/catalog/java-21.json');

  const Language(this.label, this.asset);

  final String label;
  final String asset;

  Uri get archive => Uri.parse(switch (this) {
    Language.python => 'https://docs.python.org/3.12/download.html',
    Language.java => 'https://www.oracle.com/java/technologies/javase-jdk21-doc-downloads.html',
  });
}

class MethodText {
  const MethodText(this.summary, this.detail, this.keywords);

  final String summary;
  final String detail;
  final String keywords;
}

class MethodCard {
  MethodCard.fromJson(Map<String, Object?> data)
    : id = data['id'] as String,
      language = Language.values.byName(data['language'] as String),
      type = data['type'] as String,
      name = data['name'] as String,
      signature = data['signature'] as String,
      summary = data['summary'] as String,
      detail = data['detail'] as String,
      example = data['example'] as String,
      output = data['output'] as String,
      documentation = Uri.parse(data['url'] as String),
      _terms = _normalize(
        '${data['type']} ${data['signature']} ${data['summary']} '
        '${data['detail']} ${data['tags']}',
      );

  MethodCard._localized(MethodCard source, MethodText text)
    : id = source.id,
      language = source.language,
      type = source.type,
      name = source.name,
      signature = source.signature,
      summary = text.summary,
      detail = text.detail,
      example = source.example,
      output = source.output,
      documentation = source.documentation,
      _terms = _normalize(
        '${source._terms} ${text.summary} ${text.detail} ${text.keywords}',
      );

  final String id;
  final Language language;
  final String type;
  final String name;
  final String signature;
  final String summary;
  final String detail;
  final String example;
  final String output;
  final Uri documentation;
  final String _terms;

  String get qualifiedName => '$type.$name';
}

class Catalog {
  Catalog(List<MethodCard> cards)
    : cards = List.unmodifiable(cards),
      _byId = Map.unmodifiable({for (final card in cards) card.id: card}) {
    if (cards.length != _byId.length) {
      throw const FormatException('A method card ID is duplicated.');
    }
  }

  static Future<Catalog> load() async {
    final packs = await Future.wait(
      Language.values.map((language) => rootBundle.loadString(language.asset)),
    );
    return fromPacks(packs);
  }

  static Catalog fromPacks(Iterable<String> packs) => Catalog([
    for (final pack in packs)
      for (final row in jsonDecode(pack) as List<dynamic>)
        MethodCard.fromJson(row as Map<String, Object?>),
  ]);

  final List<MethodCard> cards;
  final Map<String, MethodCard> _byId;

  MethodCard? operator [](String id) => _byId[id];

  Catalog localized(Map<String, MethodText> translations) => Catalog([
    for (final card in cards)
      if (translations[card.id] case final MethodText text)
        MethodCard._localized(card, text)
      else
        card,
  ]);

  List<MethodCard> forLanguage(Language language) => [
    for (final card in cards)
      if (card.language == language) card,
  ];

  List<String> types(Language? language) => {
    for (final card in cards)
      if (language == null || card.language == language) card.type,
  }.toList();

  List<MethodCard> search({
    String query = '',
    Language? language,
    String? type,
    Set<String>? favorites,
  }) {
    final normalized = _normalize(query);
    final compact = normalized.replaceAll(_space, '');
    final needle = compact.endsWith('()')
        ? compact.substring(0, compact.length - 2)
        : compact;
    final keywords = _words
        .allMatches(normalized)
        .map((match) => match.group(0)!)
        .where((word) => !_stopWords.contains(word))
        .toSet();
    final matches = <({MethodCard card, int rank, int order})>[];
    for (final (index, card) in cards.indexed) {
      if ((language != null && card.language != language) ||
          (type != null && card.type != type) ||
          (favorites != null && !favorites.contains(card.id))) {
        continue;
      }
      final rank = _rank(card, needle, compact, keywords);
      if (rank != null) {
        matches.add((card: card, rank: rank, order: index));
      }
    }
    matches.sort((a, b) {
      final rank = a.rank.compareTo(b.rank);
      return rank == 0 ? a.order.compareTo(b.order) : rank;
    });
    return [for (final match in matches) match.card];
  }

  int? _rank(MethodCard card, String needle, String exact, Set<String> words) {
    if (needle.isEmpty) return 0;
    final qualified = _normalize(card.qualifiedName);
    final method = _normalize(card.name);
    if (_normalize(card.signature).replaceAll(_space, '') == exact) return 0;
    if (qualified == needle) return 1;
    if (method == needle) return 2;
    if (_normalize(card.type) == needle) return 3;
    if (method.startsWith(needle) || qualified.startsWith(needle)) return 4;
    if (method.contains(needle) || qualified.contains(needle)) return 5;
    if (_qualifiedQuery.hasMatch(needle)) return null;
    if (words.isNotEmpty && words.every(card._terms.contains)) return 6;
    return null;
  }
}

final _space = RegExp(r'\s+');
final _qualifiedQuery = RegExp(r'^[a-z_][a-z0-9_]*\.');
final _words = RegExp(r'[\p{L}\p{M}\p{N}_]+', unicode: true);
const _stopWords = {
  'как',
  'по',
  'и',
  'в',
  'на',
  'из',
  'с',
  'для',
  'a',
  'an',
  'the',
  'to',
  'el',
  'la',
  'de',
  'en',
  'un',
  'una',
};

String _normalize(String value) =>
    value.toLowerCase().replaceAll('ё', 'е').trim();
