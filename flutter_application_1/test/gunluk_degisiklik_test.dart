// Tek bir günün vardiyasını elle değiştirme (değişim, izin, rapor) testleri

import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_takip/models.dart';
import 'package:vardiya_takip/services/salary_calculator.dart';

void main() {
  // 12/24: 1 Oca Gündüz, 2 Oca Gece, 3 Oca Tatil, 4 Oca Gündüz ...
  ShiftCalculator calc12_24([Map<String, String>? degisiklikler]) => ShiftCalculator(
        DateTime(2024, 1, 1),
        VardiyaSistemi.sistem12_24,
        gunlukDegisiklikler: degisiklikler,
      );

  group('ShiftCalculator günlük değişiklikler', () {
    test('gunKey sıfır dolgulu yyyy-MM-dd üretir', () {
      expect(ShiftCalculator.gunKey(DateTime(2024, 3, 5)), '2024-03-05');
      expect(ShiftCalculator.gunKey(DateTime(2024, 12, 25, 23, 59)), '2024-12-25');
    });

    test('değişiklik yoksa plan aynen kullanılır', () {
      final calc = calc12_24();
      expect(calc.degisiklikVarMi(DateTime(2024, 1, 1)), isFalse);
      expect(calc.getShiftType(DateTime(2024, 1, 1)), calc.getPlannedShiftType(DateTime(2024, 1, 1)));
    });

    test('Tatil gününe elle Gündüz yazılınca girilen saat ve süre geçerli olur', () {
      final calc = calc12_24({'2024-01-03': 'Gündüz|08:00 - 16:00'});

      expect(calc.getShiftType(DateTime(2024, 1, 3)), 'Gündüz\n(08:00 - 16:00)');
      // Preset sistemin sabit 12 saati değil, girilen 8 saat
      expect(calc.getShiftDuration(DateTime(2024, 1, 3)), 8.0);
      // Plan bilgisi korunur
      expect(calc.getPlannedShiftType(DateTime(2024, 1, 3)), contains('Tatil'));
      // Komşu günler etkilenmez
      expect(calc.getShiftType(DateTime(2024, 1, 4)), contains('Gündüz'));
      expect(calc.getShiftDuration(DateTime(2024, 1, 4)), 12.0);
    });

    test('Gece yarısını geçen elle girilmiş vardiya doğru süre verir', () {
      final calc = calc12_24({'2024-01-01': 'Gece|22:00 - 06:00'});
      expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 8.0);
    });

    test('Yıllık izin ve rapor izin günü sayılır, süre 0 olur', () {
      final calc = calc12_24({
        '2024-01-01': GunTuru.izin,
        '2024-01-02': GunTuru.rapor,
      });

      expect(calc.getShiftType(DateTime(2024, 1, 1)), 'Yıllık İzin\n(İstirahat)');
      expect(calc.getShiftType(DateTime(2024, 1, 2)), 'Raporlu\n(İstirahat)');
      expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 0.0);
      expect(calc.getShiftDuration(DateTime(2024, 1, 2)), 0.0);
    });

    test('Elle Nöbet 24 saat, elle Tatil 0 saattir', () {
      final calc = calc12_24({
        '2024-01-03': GunTuru.nobet,
        '2024-01-01': GunTuru.tatil,
      });
      expect(calc.getShiftType(DateTime(2024, 1, 3)), contains('Nöbet'));
      expect(calc.getShiftDuration(DateTime(2024, 1, 3)), 24.0);
      expect(calc.getShiftType(DateTime(2024, 1, 1)), contains('Tatil'));
      expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 0.0);
    });

    test('Saat bilgisi olmayan çalışma değişikliği varsayılan saati kullanır', () {
      expect(ShiftCalculator.degisiklikMetni(GunTuru.aksam), 'Akşam\n(16:00 - 00:00)');
      expect(ShiftCalculator.degisiklikMetni('${GunTuru.gece}|'), 'Gece\n(20:00 - 08:00)');
    });

    test('24/48 sisteminde elle Gündüz yazılan gün 24 değil girilen saati sayar', () {
      final calc = ShiftCalculator(
        DateTime(2024, 1, 1),
        VardiyaSistemi.sistem24_48,
        gunlukDegisiklikler: {'2024-01-02': 'Gündüz|08:00 - 18:00'},
      );
      expect(calc.getShiftDuration(DateTime(2024, 1, 1)), 24.0);
      expect(calc.getShiftDuration(DateTime(2024, 1, 2)), 10.0);
    });

    test('Tekrar etmeyen özel döngü dışındaki boş güne değişiklik yazılabilir', () {
      final calc = ShiftCalculator(
        DateTime(2024, 1, 1),
        VardiyaSistemi.ozelDuzen,
        ozelDongu: const ['Gündüz', 'Tatil'],
        donguTekrarEtsin: false,
        gunlukDegisiklikler: {'2024-01-10': GunTuru.izin},
      );
      expect(calc.getShiftType(DateTime(2024, 1, 9)), contains('Boş'));
      expect(calc.getShiftType(DateTime(2024, 1, 10)), contains('Yıllık İzin'));
    });
  });

  test('Aylık maaş hesabı elle değişiklikleri hesaba katar', () {
    // Ocak 2024, 12/24: 11 çalışma günü × 12 saat = 132 saat
    final planli = hesaplaAylikMaas(
      calculator: calc12_24(),
      mesaiKayitlari: const {},
      ay: DateTime(2024, 1, 1),
      saatlikUcret: 100,
      mesaiCarpan: 1.5,
      simdi: DateTime(2024, 2, 1),
    );

    // 1 Oca Gündüz → yıllık izin (-12), 3 Oca Tatil → 8 saatlik Gündüz (+8)
    final degismis = hesaplaAylikMaas(
      calculator: calc12_24({
        '2024-01-01': GunTuru.izin,
        '2024-01-03': 'Gündüz|08:00 - 16:00',
      }),
      mesaiKayitlari: const {},
      ay: DateTime(2024, 1, 1),
      saatlikUcret: 100,
      mesaiCarpan: 1.5,
      simdi: DateTime(2024, 2, 1),
    );

    expect(degismis.normalSaat, planli.normalSaat - 12 + 8);
  });
}
