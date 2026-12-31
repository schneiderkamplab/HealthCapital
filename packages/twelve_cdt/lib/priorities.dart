import 'package:twelve_cdt/language.dart';

import 'response_history.dart';
import 'outlines.dart';
export 'outlines.dart' show isNotImportant, noImportance;

const explicitZeroVersion = '12-CDT-digital-4';
bool usesExplicitZero(Data drawing) =>
    (drawing['circles'] as List).any(isNotImportant) ||
    (drawing['history']?['events'] as List? ?? const []).any(
      (e) => e['action'] == 'notImportant',
    );

/// Return zero-based positions. Saved and exported resource IDs are one-based.
List<int> resourceOrder(Map<String, dynamic>? drawing) {
  final ids = drawing?['resourceOrder'];
  final n = healthResources.length;
  if (ids is List &&
      ids.length == n &&
      ids.toSet().length == n &&
      ids.every((v) => v is int && v >= 1 && v <= n)) {
    return [for (final int id in ids) id - 1];
  }
  return List.generate(n, (i) => i);
}

/// Beltoft et al. (2026), doi:10.1177/16094069261417903, and CPW D5.1
/// (doi:10.5281/zenodo.15863743), English and Italian drawing sheets.
/// List positions identify the same resources across languages and saved drawings.
List<(String, String)> get healthResources => [
  for (final (i, pair) in _healthResources.indexed)
    (wordingFor('resource.${i + 1}', pair.$1), pair.$2),
];
const _healthResources = [
  ('My relationships with friends', 'I miei rapporti con gli amici'),
  ('My relationships with family members', 'I miei rapporti con i familiari'),
  ('My family’s history of illness', 'Malattie nella storia familiare'),
  (
    'Communicating with health professionals',
    'Comunicare con i professionisti sanitari',
  ),
  (
    'Government attention and support for the health care system',
    'Attenzione e sostegno del governo al sistema sanitario',
  ),
  (
    'Availability of information about health and illness',
    'Disponibilità di informazioni sulla salute e sulle malattie',
  ),
  ('My education', 'La mia istruzione'),
  ('Other languages I understand', 'Altre lingue che capisco'),
  ('Access to digital technology', 'Accesso alle tecnologie digitali'),
  (
    'Being able to afford medicines and health care',
    'Potermi permettere farmaci e cure mediche',
  ),
  (
    'Being able to afford healthy, high-quality food',
    'Potermi permettere cibo sano e di alta qualità',
  ),
  ('My ability to handle stress', 'La mia capacità di gestire lo stress'),
];

// Describe each topic without suggesting an importance or requiring an explanation.
List<(String, String)> get resourceDescriptions => [
  for (final (i, pair) in _resourceDescriptions.indexed)
    (wordingFor('description.${i + 1}', pair.$1), pair.$2),
];
const _resourceDescriptions = [
  (
    'Think about your relationships with friends and how you feel around them.',
    'Pensa ai rapporti con gli amici e a come ti senti con loro.',
  ),
  (
    'Think about your ties with family members, whether you feel close or distant.',
    'Pensa ai legami con i tuoi familiari, sia stretti che distanti.',
  ),
  (
    'Think about illnesses your relatives have had, even if only one person was affected.',
    'Pensa alle malattie che hanno avuto i tuoi familiari, anche se hanno riguardato una sola persona.',
  ),
  (
    'How you and health professionals, such as doctors and nurses, exchange information, understand each other and discuss your concerns.',
    'Come tu e i professionisti sanitari, per esempio medici e infermieri, vi scambiate informazioni, vi capite e affrontate i tuoi dubbi.',
  ),
  (
    'The priority the government gives to health care and how it supports services such as clinics and hospitals.',
    'La priorità che il governo dà alla sanità e il sostegno che offre ad ambulatori e ospedali.',
  ),
  (
    'What information is available about staying well or living with an illness, in print, online or from people.',
    'Quali informazioni sono disponibili su come stare bene o convivere con una malattia, su carta, online o tramite altre persone.',
  ),
  (
    'The schooling, studies or training you’ve had and how far you went with them.',
    'Le scuole, gli studi o i corsi di formazione che hai seguito e il livello raggiunto.',
  ),
  (
    'Languages besides your first language that you understand when you hear or read them.',
    'Le lingue oltre alla tua lingua madre che capisci quando le ascolti o le leggi.',
  ),
  (
    'Being able to use devices such as a phone, computer or fitness tracker when you need them, even if they’re shared.',
    'Poter usare quando ti servono un telefono, un computer o uno smartwatch, anche se li condividi con altri.',
  ),
  (
    'Having enough money to pay for medicines, appointments and treatment.',
    'Avere abbastanza soldi per pagare farmaci, visite e cure.',
  ),
  (
    'Having enough money for food you consider healthy and of good quality.',
    'Avere abbastanza soldi per alimenti che consideri sani e di buona qualità.',
  ),
  (
    'How well you feel you can cope when things get stressful.',
    'Quanto senti di riuscire a far fronte alle situazioni stressanti.',
  ),
];

/// The containing circle is centered at (0,0) with radius 1000.
/// Coordinates and radii are integer units independent of screen size.
const boardRadius = 1000;
bool validDrawing(Data values, {bool allowPartial = false}) {
  final circles = values['circles'], note = values['note'];
  if (values.containsKey('history') &&
      !validHistory(
        values['history'],
        drawing: true,
        check: (key, v) {
          final i = int.tryParse(key);
          return i != null && i >= 1 && i <= 12 && (v == null || validShape(v));
        },
      )) {
    return false;
  }
  if (values.length != (values.containsKey('history') ? 3 : 2) ||
      note is! String ||
      note.length > 500 ||
      circles is! List ||
      circles.length != healthResources.length) {
    return false;
  }
  return circles.any(validShape) &&
      circles.every((c) => (allowPartial && c == null) || validShape(c));
}

bool validShape(dynamic item) {
  if (item is! Data) return false;
  if (isNotImportant(item)) return true;
  if (item.containsKey('outline')) {
    return validOutline(item, boardRadius);
  }
  if (item.length != 3) return false;
  final x = item['x'], y = item['y'], r = item['r'];
  if (x is! int ||
      y is! int ||
      r is! int ||
      r < 1 ||
      r > boardRadius ||
      x.abs() > boardRadius ||
      y.abs() > boardRadius) {
    return false;
  }
  final room = boardRadius - r;
  if (x * x + y * y > room * room) return false;
  return true;
}

typedef ResourceRank = ({int index, int rank, double share});

/// Only positive areas receive a priority rank. Explicit zeros remain answered.
/// Overlapping shapes retain their full areas.
/// Equal areas share a rank, e.g. 1, 2, 2, 4.
List<ResourceRank> rankResources(List<Data?> circles) {
  final weights = circles.map((c) => c == null ? 0.0 : shapeArea(c)).toList();
  final sum = weights.reduce((a, b) => a + b);
  return [
    for (final (i, w) in weights.indexed)
      if (w > 0)
        (
          index: i,
          rank: 1 + weights.where((other) => other > w).length,
          share: w / sum,
        ),
  ]..sort(
    (a, b) => a.rank == b.rank
        ? a.index.compareTo(b.index)
        : a.rank.compareTo(b.rank),
  );
}
