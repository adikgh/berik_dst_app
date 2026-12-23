import 'package:berik_dst/music.dart';
import 'package:berik_dst/widgets/bye.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('«Кеттім» көрінісі лауазымға сай', () {
    expect(Bye.of(['courier', 'tasks']), Bye.road);
    expect(Bye.of(['team', 'orders', 'dist', 'kitchen', 'tasks']), Bye.plane); // Админ
    expect(Bye.of(['orders', 'dist', 'kitchen', 'tasks']), Bye.liquid); // Менеджер
    expect(Bye.of(['orders', 'tasks']), Bye.liquid); // Опер
    expect(Bye.of(['dist', 'tasks']), Bye.plane); // Раздача
    expect(Bye.of(['kitchen', 'tasks']), Bye.sun); // Повар
    expect(Bye.of(['tasks']), Bye.sun);
  });

  test('Әуен тәулік уақытына сай, төртеуі де бар', () {
    expect([for (final h in [5, 10, 11, 16, 17, 21, 22, 4]) Music.track(h)], [4, 4, 1, 1, 2, 2, 3, 3]);
  });
}
