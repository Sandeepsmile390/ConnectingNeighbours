/// Multi-term case-insensitive Unicode search helper.
/// Matches when every whitespace-separated query token appears in at least
/// one field (works smoothly for English, Hindi, and mixed text).
bool matchesSearch(String query, List<String?> fields) {
  final terms = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (terms.isEmpty) return true;
  final haystack =
      fields.whereType<String>().map((s) => s.toLowerCase()).join(' ');
  return terms.every(haystack.contains);
}

