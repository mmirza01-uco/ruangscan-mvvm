/// Numbers as people type them on site, and as the app shows them.
/// Everything is stored in whole millimetres; people see metres with a comma ("7,20 m").
library;

String formatM(int mm, {int decimals = 2}) => (mm / 1000).toStringAsFixed(decimals).replaceAll('.', ',');

String formatMeters(int mm) => '${formatM(mm)} m';

/// Area in m² from mm² (comes in as double from the shoelace formula).
String formatArea(double mm2) => '${(mm2 / 1e6).toStringAsFixed(2).replaceAll('.', ',')} m²';

/// Result of checking one measurement field.
class MeasureCheck {
  const MeasureCheck({this.mm, this.error, this.suggestionMm});

  /// Parsed value, rounded to whole centimetres. Null when the field is empty or unreadable.
  final int? mm;

  /// Blocking problem (empty, not a number, outside 0,50–100 m).
  final String? error;

  /// A likely typo ("72" probably meant 7,20). Shown as advice, never blocks.
  final int? suggestionMm;

  bool get ok => error == null && mm != null;
}

/// Rules from state S08: 0,50 to 100 m, two decimals, comma and dot both accepted,
/// odd numbers get a suggestion rather than a block.
MeasureCheck checkMeters(String raw, {int minMm = 500, int maxMm = 100000, int oddAboveMm = 30000}) {
  final text = raw.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (text.isEmpty) return const MeasureCheck(error: 'Wajib diisi.');
  final value = double.tryParse(text);
  if (value == null || value.isNaN || value.isInfinite || text.split('.').length > 2) {
    return const MeasureCheck(error: 'Tulis angka, contoh 7,20.');
  }
  final mm = (value * 100).round() * 10; // round to the centimetre
  final suggestion = _suggest(mm, minMm, oddAboveMm);
  if (mm < minMm) return MeasureCheck(mm: mm, error: 'Minimal ${formatMeters(minMm)}');
  if (mm > maxMm) return MeasureCheck(mm: mm, error: 'Maksimal ${formatM(maxMm, decimals: 0)} m', suggestionMm: suggestion);
  return MeasureCheck(mm: mm, suggestionMm: suggestion);
}

/// "72" → 7,20 m (forgot the comma), "720" → 7,20 m (typed centimetres).
int? _suggest(int mm, int minMm, int oddAboveMm) {
  if (mm < oddAboveMm) return null;
  for (final div in [10, 100, 1000]) {
    final s = ((mm / div) / 10).round() * 10;
    if (s >= minMm && s < oddAboveMm) return s;
  }
  return null;
}

/// Text to put back in a field (no unit): 7200 → "7,20".
String fieldText(int mm) => formatM(mm);
