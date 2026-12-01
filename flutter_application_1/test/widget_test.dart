// Vardiya Takip - Temel Birim Testleri

import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_takip/models.dart';
import 'package:vardiya_takip/services/shift_service.dart';

void main() {
  test('ShiftCalculator - 12/24 sistemi doğru hesaplıyor', () {
    final calc = ShiftCalculator(
      DateTime(2024, 1, 1),
      VardiyaSistemi.sistem12_24,
    );

    // Gün 0 → Gündüz (12 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Gündüz'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 12.0);
    // Gün 1 → Gece (12 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 2)), contains('Gece'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 2)), 12.0);
    // Gün 2 → Tatil (0 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 3)), contains('Tatil'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 3)), 0.0);
    // Gün 3 → tekrar Gündüz (döngü)
    expect(calc.getShiftType(DateTime(2024, 1, 4)), contains('Gündüz'));
  });

  test('ShiftCalculator - 12/36 sistemi doğru hesaplıyor', () {
    final calc = ShiftCalculator(
      DateTime(2024, 1, 1),
      VardiyaSistemi.sistem12_36,
    );

    // Gün 0 → Gündüz (12 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Gündüz'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 12.0);
    // Gün 1 → Gece (12 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 2)), contains('Gece'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 2)), 12.0);
    // Gün 2 → Tatil (0 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 3)), contains('Tatil'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 3)), 0.0);
    // Gün 3 → Tatil (0 saat)
    expect(calc.getShiftType(DateTime(2024, 1, 4)), contains('Tatil'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 4)), 0.0);
    // Gün 4 → tekrar Gündüz (döngü)
    expect(calc.getShiftType(DateTime(2024, 1, 5)), contains('Gündüz'));
  });

  test('ShiftCalculator - 24/48 sistemi doğru hesaplıyor', () {
    final calc = ShiftCalculator(
      DateTime(2024, 1, 1),
      VardiyaSistemi.sistem24_48,
    );

    expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Nöbet'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 24.0);
    expect(calc.getShiftType(DateTime(2024, 1, 2)), contains('Tatil'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 2)), 0.0);
    expect(calc.getShiftType(DateTime(2024, 1, 3)), contains('Tatil'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 3)), 0.0);
    expect(calc.getShiftType(DateTime(2024, 1, 4)), contains('Nöbet'));
  });

  test('ShiftCalculator - özel döngü ve gece yarısını aşan saatler doğru çalışıyor', () {
    final calc = ShiftCalculator(
      DateTime(2024, 1, 1),
      VardiyaSistemi.ozelDuzen,
      ozelDongu: [
        'Gündüz|08:00-16:00',
        'Akşam|16:00-00:00',
        'Gece|20:00-04:00',
        'Tatil',
      ],
    );

    // 08:00 - 16:00 -> 8 saat
    expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Gündüz'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 8.0);

    // 16:00 - 00:00 -> 8 saat (gece yarısı bitiş)
    expect(calc.getShiftType(DateTime(2024, 1, 2)), contains('Akşam'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 2)), 8.0);

    // 20:00 - 04:00 -> 8 saat (gece yarısını aşan)
    expect(calc.getShiftType(DateTime(2024, 1, 3)), contains('Gece'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 3)), 8.0);

    // Tatil -> 0 saat
    expect(calc.getShiftType(DateTime(2024, 1, 4)), contains('Tatil'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 4)), 0.0);

    // Gün 5 -> tekrar döngü başı
    expect(calc.getShiftType(DateTime(2024, 1, 5)), contains('Gündüz'));
  });

  test('ShiftCalculator - 20+ günden uzun tekrar eden özel döngü devam ediyor', () {
    // 25 günlük döngü
    final cycle25 = List.generate(25, (i) => i % 2 == 0 ? 'Gündüz' : 'Tatil');
    final calc = ShiftCalculator(
      DateTime(2024, 1, 1),
      VardiyaSistemi.ozelDuzen,
      ozelDongu: cycle25,
      donguTekrarEtsin: true,
    );

    // 0. gün Gündüz
    expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Gündüz'));
    // 24. gün (döngünün son günü) Gündüz
    expect(calc.getShiftType(DateTime(2024, 1, 25)), contains('Gündüz'));
    // 25. gün (döngü tekrar ediyor, başa sarıyor)
    expect(calc.getShiftType(DateTime(2024, 1, 26)), contains('Gündüz'));
    // 50. gün (2. tur başı)
    expect(calc.getShiftType(DateTime(2024, 2, 20)), contains('Gündüz'));
  });

  test('ShiftCalculator - tekrar etmeyen özel döngü bittiğinde Boş (Veri Yok) döner', () {
    // 25 günlük döngü, donguTekrarEtsin = false
    final cycle25 = List.generate(25, (i) => i % 2 == 0 ? 'Gündüz' : 'Tatil');
    final calc = ShiftCalculator(
      DateTime(2024, 1, 1),
      VardiyaSistemi.ozelDuzen,
      ozelDongu: cycle25,
      donguTekrarEtsin: false,
    );

    // Başlangıçtan önceki gün Boş
    expect(calc.getShiftType(DateTime(2023, 12, 31)), contains('Boş'));
    expect(calc.getShiftDuration(DateTime(2023, 12, 31)), 0.0);

    // Döngü içi: 0. gün Gündüz
    expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Gündüz'));
    // Döngü içi: 24. gün Gündüz
    expect(calc.getShiftType(DateTime(2024, 1, 25)), contains('Gündüz'));

    // Döngü dışı: 25. gün ve sonrası Boş (Veri Yok) ve 0 saat
    expect(calc.getShiftType(DateTime(2024, 1, 26)), contains('Boş'));
    expect(calc.getShiftDuration(DateTime(2024, 1, 26)), 0.0);
    expect(calc.getShiftType(DateTime(2024, 2, 1)), contains('Boş'));
    expect(calc.getShiftDuration(DateTime(2024, 2, 1)), 0.0);
  });

  test('ShiftService - hesaplaBildirimZamani belirtilen saat kadar önceye ayarlar', () {
    final baslangic = DateTime(2024, 1, 1, 8, 0); // 08:00
    // 2 saat önce -> 06:00
    expect(
      ShiftService.hesaplaBildirimZamani(baslangic, 2),
      DateTime(2024, 1, 1, 6, 0),
    );
    // 1 saat önce -> 07:00
    expect(
      ShiftService.hesaplaBildirimZamani(baslangic, 1),
      DateTime(2024, 1, 1, 7, 0),
    );
    // 3 saat önce -> 05:00
    expect(
      ShiftService.hesaplaBildirimZamani(baslangic, 3),
      DateTime(2024, 1, 1, 5, 0),
    );
    // Gece 00:00 başlangıç için 2 saat önce -> bir önceki gün 22:00
    final geceBaslangic = DateTime(2024, 1, 2, 0, 0);
    expect(
      ShiftService.hesaplaBildirimZamani(geceBaslangic, 2),
      DateTime(2024, 1, 1, 22, 0),
    );
  });

  test('ShiftService - bildirimMetniOlustur dinamik süreli metin üretir', () {
    expect(
      ShiftService.bildirimMetniOlustur('Gündüz\n(08:00-16:00)', 2),
      'Gündüz (08:00-16:00) vardiyanız 2 saat sonra başlıyor!',
    );
    expect(
      ShiftService.bildirimMetniOlustur('Gece', 1),
      'Gece vardiyanız 1 saat sonra başlıyor!',
    );
    expect(
      ShiftService.bildirimMetniOlustur('Nöbet', 3),
      'Nöbet vardiyanız 3 saat sonra başlıyor!',
    );
  });
}
