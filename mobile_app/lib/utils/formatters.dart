/// Formatting helpers for Indian Rupee currency and dates.
class AppFormatters {
  AppFormatters._();

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Formats a numeric amount using the Indian numbering system, e.g. `₹1,24,990`.
  static String formatInr(num amount) {
    final isNegative = amount < 0;
    final rounded = amount.abs().round();
    final digits = rounded.toString();

    String formatted;
    if (digits.length <= 3) {
      formatted = digits;
    } else {
      final lastThree = digits.substring(digits.length - 3);
      var rest = digits.substring(0, digits.length - 3);
      final groups = <String>[];
      while (rest.length > 2) {
        groups.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) {
        groups.insert(0, rest);
      }
      formatted = '${groups.join(',')},$lastThree';
    }

    return '${isNegative ? '-' : ''}₹$formatted';
  }

  /// Formats a DateTime as `24 Dec 2026`.
  static String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')} '
        '${_months[date.month - 1]} ${date.year}';
  }

  /// Formats a DateTime as `24 Dec, 08:23 PM`.
  static String formatDateTime(DateTime date) {
    final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day.toString().padLeft(2, '0')} '
        '${_months[date.month - 1]} ${date.year}, '
        '${hour12.toString().padLeft(2, '0')}:$minute $period';
  }
}
