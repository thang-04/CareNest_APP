/// Chuẩn hóa giờ người dùng gõ tay về dạng `HH:mm` mà BE nhận.
///
/// Nhận các cách gõ quen thuộc: `9:25`, `09:25`, `9h25`, `9H25`, `9g25`,
/// `9 giờ 25`, `9.25`, `925`, `0925`, `9h`, `9`. Trả `null` khi không đọc được
/// hoặc giờ/phút ngoài khoảng 00:00–23:59.
String? normalizeClockTime(String input) {
  final text = input.trim().toLowerCase();
  if (text.isEmpty) return null;
  final match = RegExp(
    r'^(\d{1,2})\s*(?:[:h.g]|giờ)?\s*(\d{2})?\s*(?:p|ph|phút)?$',
  ).firstMatch(text);
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2) ?? '0');
  if (hour > 23 || minute > 59) return null;
  return '${_two(hour)}:${_two(minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');
