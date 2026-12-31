import 'response_history.dart';
import 'outlines.dart';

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

/// Digital adaptation of Beltoft et al. (2026), DOI
/// 10.1177/16094069261417903. List order fixes the resource numbers.
const healthResources = [
  ('Friendships', 'Amicizie'),
  ('Family relationships', 'Legami familiari'),
  ('Illnesses that run in my family', 'Malattie presenti nella mia famiglia'),
  ('Talking with my care providers', 'Dialogo con chi mi cura'),
  ('Public support for health services', 'Sostegno pubblico alla sanità'),
  (
    'Finding information about health and illness',
    'Accesso a informazioni su salute e malattie',
  ),
  ('My education', 'La mia formazione'),
  ('Other languages I understand', 'Altre lingue che capisco'),
  ('Access to digital tools', 'Accesso agli strumenti digitali'),
  ('Affording care and medicines', 'Poter pagare cure e farmaci'),
  ('Affording nutritious food', 'Poter acquistare cibo di qualità'),
  ('Managing stress', 'Gestione dello stress'),
];

// Plain-language prompts for the digital task, in resource-number order.
const resourceDescriptions = [
  (
    'The friendships you can turn to for company, understanding or practical help.',
    'Le amicizie su cui puoi contare per compagnia, ascolto o aiuto pratico.',
  ),
  (
    'How your relationships with family members affect your well-being.',
    'Come i rapporti con i familiari incidono sul tuo benessere.',
  ),
  (
    'How health conditions shared by relatives shape the way you think about your health.',
    'Come le malattie ricorrenti in famiglia influenzano il tuo modo di pensare alla salute.',
  ),
  (
    'Being able to ask questions, explain concerns and understand the answers you receive.',
    'Poter fare domande, spiegare i tuoi dubbi e capire le risposte di chi ti cura.',
  ),
  (
    'How public funding or services help you get the care you need.',
    'Come i finanziamenti o i servizi pubblici ti aiutano a ricevere le cure necessarie.',
  ),
  (
    'Knowing where to look for reliable information and how to make sense of it.',
    'Sapere dove cercare informazioni affidabili e come interpretarle.',
  ),
  (
    'Knowledge and skills gained through school, further study or training.',
    'Le conoscenze e le capacità acquisite a scuola, con gli studi o la formazione.',
  ),
  (
    'Using languages besides your main language to find information or talk about health.',
    'Usare altre lingue per trovare informazioni o parlare della tua salute.',
  ),
  (
    'Having a phone, computer or internet connection to use health information and services.',
    'Disporre di telefono, computer o internet per accedere a informazioni e servizi sanitari.',
  ),
  (
    'Being able to cover your share of the cost of appointments, treatments and medicines.',
    'Poter sostenere la tua parte dei costi di visite, trattamenti e farmaci.',
  ),
  (
    'Having enough money for food that meets your nutritional needs.',
    'Avere denaro sufficiente per alimenti adatti alle tue necessità nutrizionali.',
  ),
  (
    'The time, support and ways you have to cope with pressure and recover.',
    'Il tempo, il sostegno e le strategie per affrontare lo stress e recuperare.',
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

/// Overlapping shapes retain their full areas.
/// Equal areas share a rank, e.g. 1, 2, 2, 4.
List<ResourceRank> rankResources(List<Data?> circles) {
  final weights = circles.map((c) => c == null ? 0.0 : shapeArea(c)).toList();
  final sum = weights.reduce((a, b) => a + b);
  return [
    for (final (i, w) in weights.indexed)
      if (circles[i] != null)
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
