/// Strict input validation helpers mirroring backend constraints.
class Validators {
  Validators._();

  static String? required(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  /// Parses an optional marketplace price allowing up to 2 decimal places.
  /// Returns `null` when invalid, or a `PriceResult` distinguishing empty vs valid.
  static PriceParseResult parsePrice(String raw, {bool required = false}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return required
          ? const PriceParseResult.invalid('Enter a valid price')
          : const PriceParseResult.omitted();
    }
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(trimmed)) {
      return const PriceParseResult.invalid(
        'Enter a valid amount (e.g. 250 or 250.50)',
      );
    }
    final value = double.tryParse(trimmed);
    if (value == null || !value.isFinite || value <= 0) {
      return const PriceParseResult.invalid('Price must be greater than 0');
    }
    return PriceParseResult.valid(value);
  }

  /// Validates and constructs a local DateTime from `YYYY-MM-DD HH:mm`.
  static DateTime? parseLocalEventDate(String input) {
    final match =
        RegExp(r'^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2})$').firstMatch(
      input.trim(),
    );
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final hour = int.parse(match.group(4)!);
    final minute = int.parse(match.group(5)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    final dt = DateTime(year, month, day, hour, minute);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return dt;
  }

  static String? optionalUrl(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return 'Enter a valid http:// or https:// link';
    }
    return null;
  }
}

class PriceParseResult {
  const PriceParseResult._({
    required this.isValid,
    this.value,
    this.error,
  });

  const PriceParseResult.omitted() : this._(isValid: true);
  const PriceParseResult.valid(double amount)
      : this._(isValid: true, value: amount);
  const PriceParseResult.invalid(String message)
      : this._(isValid: false, error: message);

  final bool isValid;
  final double? value;
  final String? error;
}

