import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';

void main() {
  test('오늘 날짜를 새로 읽어도 고른 달은 그대로 남는다', () {
    var now = DateTime(2026, 3, 18);
    final container = ProviderContainer(
      overrides: [todayProvider.overrideWith((ref) => now)],
    );
    addTearDown(container.dispose);
    container.listen(selectedMonthProvider, (_, _) {});

    container.read(selectedMonthProvider.notifier).shift(-1);
    now = DateTime(2026, 3, 19);
    container.invalidate(todayProvider);

    expect(container.read(todayProvider), DateTime(2026, 3, 19));
    expect(container.read(selectedMonthProvider), DateTime(2026, 2));
  });
}
