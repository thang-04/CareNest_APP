import 'package:carenest_app/features/teacher/activity_schedule/domain/activity_schedule.dart';

/// Lịch giả tuần 12–16/10 theo mockup T10; thứ Hai đang ở hoạt động Tạo hình (khớp Trang chủ GV).
class FakeActivityScheduleSource implements ActivityScheduleSource {
  const FakeActivityScheduleSource();

  static const _common = [
    ScheduleEntry(title: 'Đón trẻ · Thể dục sáng', detail: 'Bài “Chim sẻ”'),
  ];
  static const _tail = [
    ScheduleEntry(title: 'Ăn trưa · Ngủ trưa', detail: 'Đến 14:00'),
    ScheduleEntry(title: 'Hoạt động chiều', detail: 'Ôn bài hát “Mùa thu”'),
    ScheduleEntry(title: 'Nêu gương · Trả trẻ', detail: 'Đánh giá cuối ngày'),
  ];

  @override
  Future<WeekSchedule> loadWeek(String classId, {DateTime? weekOf}) async =>
      WeekSchedule(
        weekStart: DateTime(2026, 10, 12),
        theme: 'Mùa thu của bé',
        days:
            weekOf != null &&
                (weekOf.isBefore(DateTime(2026, 10, 12)) ||
                    !weekOf.isBefore(DateTime(2026, 10, 19)))
            ? {}
            : {
                DateTime.monday: const [
                  ..._common,
                  ScheduleEntry(
                    title: 'Hoạt động học: Tạo hình',
                    detail: 'Tô màu chiếc lá mùa thu',
                    goals: [
                      ScheduleGoal(
                        id: 'goal-12',
                        number: 12,
                        text: 'Trẻ phối hợp màu sắc và tô trong phạm vi hình.',
                      ),
                      ScheduleGoal(
                        id: 'goal-18',
                        number: 18,
                        text: 'Trẻ mạnh dạn giới thiệu sản phẩm của mình.',
                      ),
                    ],
                  ),
                  ScheduleEntry(
                    title: 'Hoạt động ngoài trời',
                    detail: 'Quan sát cây xanh sân trường',
                  ),
                  ScheduleEntry(
                    title: 'Hoạt động góc',
                    detail: 'Góc nghệ thuật · góc xây dựng',
                  ),
                  ..._tail,
                ],
                DateTime.tuesday: const [
                  ..._common,
                  ScheduleEntry(
                    title: 'Hoạt động học: Âm nhạc',
                    detail: 'Hát “Lá vàng rơi”',
                  ),
                  ScheduleEntry(
                    title: 'Hoạt động ngoài trời',
                    detail: 'Nhặt lá làm tranh',
                  ),
                  ..._tail,
                ],
                DateTime.wednesday: const [
                  ..._common,
                  ScheduleEntry(
                    title: 'Hoạt động học: Làm quen toán',
                    detail: 'Đếm số lá trong nhóm',
                  ),
                  ScheduleEntry(
                    title: 'Trò chơi vận động',
                    detail: 'Mèo đuổi chuột',
                  ),
                  ..._tail,
                ],
                DateTime.thursday: const [
                  ..._common,
                  ScheduleEntry(
                    title: 'Hoạt động học: Văn học',
                    detail: 'Truyện “Chiếc lá nhỏ”',
                  ),
                  ScheduleEntry(
                    title: 'Hoạt động góc',
                    detail: 'Góc phân vai · bán hàng',
                  ),
                  ..._tail,
                ],
                DateTime.friday: const [
                  ..._common,
                  ScheduleEntry(
                    title: 'Hoạt động học: Khám phá',
                    detail: 'Mùa thu có gì?',
                  ),
                  ScheduleEntry(
                    title: 'Sinh hoạt cuối tuần',
                    detail: 'Bình bầu bé ngoan',
                  ),
                  ..._tail,
                ],
              },
      );
}
