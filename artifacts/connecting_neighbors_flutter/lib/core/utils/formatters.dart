import 'package:intl/intl.dart';

final _inrWholeFormat = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

final _inrDecimalFormat = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

/// Format an amount in Indian Rupees (e.g., ₹1,25,000 or ₹250.50).
String formatInr(num? amount, {String fallback = 'Free'}) {
  if (amount == null) return fallback;
  if (amount == amount.roundToDouble()) {
    return _inrWholeFormat.format(amount);
  }
  return _inrDecimalFormat.format(amount);
}

/// Relative timestamp suitable for feed cards and activity lists.
String formatRelativeTime(DateTime dateTime, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(dateTime.toLocal());
  if (diff.isNegative) {
    final ahead = dateTime.toLocal().difference(current);
    if (ahead.inMinutes < 60) return 'in ${ahead.inMinutes.clamp(1, 59)}m';
    if (ahead.inHours < 24) return 'in ${ahead.inHours}h';
    if (ahead.inDays < 7) return 'in ${ahead.inDays}d';
    return DateFormat('d MMM').format(dateTime.toLocal());
  }
  if (diff.inSeconds < 45) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return DateFormat('d MMM y').format(dateTime.toLocal());
}

String formatEventDateTime(DateTime dt) {
  return DateFormat('EEE, d MMM · h:mm a').format(dt.toLocal());
}

String formatShortDate(DateTime dt) {
  return DateFormat('d MMM y').format(dt.toLocal());
}

String formatTimeOnly(DateTime dt) {
  return DateFormat('h:mm a').format(dt.toLocal());
}

String timeBasedGreeting({DateTime? now}) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String firstNameOf(String? fullName) {
  final trimmed = (fullName ?? '').trim();
  if (trimmed.isEmpty) return 'Neighbor';
  return trimmed.split(RegExp(r'\s+')).first;
}

String initialsOf(String? fullName) {
  final parts = (fullName ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'N';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

/// Numeric semver comparison (strict x.y.z only).
/// Returns true only when [candidate] is strictly newer than [current].
bool isNewerVersion(String? candidate, String current) {
  final regex = RegExp(r'^\d+\.\d+\.\d+$');
  if (candidate == null || !regex.hasMatch(candidate) || !regex.hasMatch(current)) {
    return false;
  }
  final a = candidate.split('.').map(int.parse).toList();
  final b = current.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

