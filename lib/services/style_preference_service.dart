import '../models/outfit.dart';
import 'database_service.dart';

class StylePreferenceService {
  StylePreferenceService._();

  static const _itemScoresKey = 'item_scores_v1';
  static const _pairScoresKey = 'pair_scores_v1';
  static const _acceptedCountsKey = 'accepted_counts_v1';
  static const _rejectedCountsKey = 'rejected_counts_v1';

  static Map<String, double> _readScores(String key) {
    final raw = DatabaseService.getStylePreference(key);
    if (raw is! Map) return {};
    return raw.map(
      (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
    );
  }

  static double scoreForItem(String itemId) =>
      _readScores(_itemScoresKey)[itemId] ?? 0;

  static double scoreForPair(String first, String second) =>
      _readScores(_pairScoresKey)[_pairKey(first, second)] ?? 0;

  static Future<void> recordAccepted(
    Iterable<String> proposedItemIds,
    Iterable<String> currentItemIds,
  ) async {
    await _adjustItems(proposedItemIds, 1);
    await _adjustPairs([...currentItemIds, ...proposedItemIds], 1);
    await _incrementCounts(_acceptedCountsKey, proposedItemIds);
  }

  static Future<void> recordRejected(Iterable<String> proposedItemIds) async {
    await _adjustItems(proposedItemIds, -1);
    await _incrementCounts(_rejectedCountsKey, proposedItemIds);
  }

  static Future<void> recordSaved(Iterable<String> itemIds) async {
    await _adjustItems(itemIds, 2);
    await _adjustPairs(itemIds, 2);
  }

  static Future<void> recordWorn(Outfit outfit) async {
    await _adjustItems(outfit.itemIds, 3);
    await _adjustPairs(outfit.itemIds, 3);
  }

  static Future<void> _adjustItems(
    Iterable<String> itemIds,
    double delta,
  ) async {
    final scores = _readScores(_itemScoresKey);
    for (final itemId in itemIds.toSet()) {
      scores[itemId] = (scores[itemId] ?? 0) + delta;
    }
    await DatabaseService.saveStylePreference(_itemScoresKey, scores);
  }

  static Future<void> _adjustPairs(
    Iterable<String> itemIds,
    double delta,
  ) async {
    final ids = itemIds.toSet().toList()..sort();
    final scores = _readScores(_pairScoresKey);
    for (var i = 0; i < ids.length; i++) {
      for (var j = i + 1; j < ids.length; j++) {
        final key = _pairKey(ids[i], ids[j]);
        scores[key] = (scores[key] ?? 0) + delta;
      }
    }
    await DatabaseService.saveStylePreference(_pairScoresKey, scores);
  }

  static Future<void> _incrementCounts(
    String key,
    Iterable<String> itemIds,
  ) async {
    final raw = DatabaseService.getStylePreference(key);
    final counts = raw is Map
        ? raw.map(
            (key, value) => MapEntry(key.toString(), (value as num).toInt()),
          )
        : <String, int>{};
    for (final itemId in itemIds.toSet()) {
      counts[itemId] = (counts[itemId] ?? 0) + 1;
    }
    await DatabaseService.saveStylePreference(key, counts);
  }

  static String _pairKey(String first, String second) {
    final pair = [first, second]..sort();
    return '${pair[0]}::${pair[1]}';
  }
}
