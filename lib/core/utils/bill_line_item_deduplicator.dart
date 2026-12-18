/// Shared helper to prevent duplicate line items in Doctor & Receptionist
/// bill creators and editors.
class BillLineItemDeduplicator {
  BillLineItemDeduplicator._();

  /// Normalizes a line item name for duplicate comparison
  /// (trimmed, lowercased, collapsed whitespace).
  static String normalize(String name) {
    return name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Returns `true` if [existingNames] already contains [candidateName]
  /// after normalization.
  static bool containsName(
    Iterable<String> existingNames,
    String candidateName,
  ) {
    final target = normalize(candidateName);
    if (target.isEmpty) return false;
    return existingNames.any((n) => normalize(n) == target);
  }

  /// Returns the first duplicate display name found in [names], or `null` if
  /// all non-empty names are unique.
  static String? findFirstDuplicate(Iterable<String> names) {
    final seen = <String>{};
    for (final raw in names) {
      final norm = normalize(raw);
      if (norm.isEmpty) continue;
      if (!seen.add(norm)) {
        return raw.trim();
      }
    }
    return null;
  }
}
