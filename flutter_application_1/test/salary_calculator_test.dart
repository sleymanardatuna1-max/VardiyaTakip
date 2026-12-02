import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_takip/models.dart';
import 'package:vardiya_takip/services/salary_calculator.dart';

void main() {
  group('hesaplaAylikMaas Unit Tests', () {
    final baslangic = DateTime(2026, 5, 1);
    final mayis = DateTime(2026, 5, 1);

    test('sistem12_24 ile normal saat ve normal kazanç doğru hesaplanır', () {
      final calc = ShiftCalculator(baslangic, VardiyaSistemi.sistem12_24);

      final ozet = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: const {},
        ay: mayis,
        saatlikUcret: 200.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 1),
      );

      // Mayıs 31 gün: 12/24 sisteminde 21 çalışma günü * 12 saat = 252 saat
      expect(ozet.normalSaat, 252.0);
      expect(ozet.mesaiSaat, 0.0);
      expect(ozet.normalKazanc, 50400.0);
      expect(ozet.mesaiKazanc, 0.0);
      expect(ozet.toplam, 50400.0);
    });

    test('Mesai kaydı ve çarpan değişimi mesaiKazanc ile toplamı orantılı artırır', () {
      final calc = ShiftCalculator(baslangic, VardiyaSistemi.sistem12_24);
      final mesailer = <String, double>{
        '2026-5-3': 4.0, // Tatil gününe denk gelse bile sayılır
        '2026-5-10': 2.5,
      };

      final ozet15 = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: 200.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 1),
      );

      expect(ozet15.mesaiSaat, 6.5);
      expect(ozet15.mesaiKazanc, 1950.0);
      expect(ozet15.toplam, 52350.0);

      final ozet20 = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: 200.0,
        mesaiCarpan: 2.0,
        simdi: DateTime(2026, 6, 1),
      );

      expect(ozet20.mesaiSaat, 6.5);
      expect(ozet20.mesaiKazanc, 2600.0);
      expect(ozet20.toplam, 53000.0);
    });

    test('Başka aya ait mesai kayıtları seçili ayı etkilemez', () {
      final calc = ShiftCalculator(baslangic, VardiyaSistemi.sistem12_24);
      final mesailer = <String, double>{
        '2026-4-30': 8.0,
        '2026-6-1': 5.0,
        '2026-5-2': 3.0,
      };

      final ozet = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: 100.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 1),
      );

      expect(ozet.mesaiSaat, 3.0);
      expect(ozet.mesaiKazanc, 450.0);
    });

    test('Ücret 0 veya negatif olduğunda tüm kazançlar 0 döner', () {
      final calc = ShiftCalculator(baslangic, VardiyaSistemi.sistem12_24);
      final mesailer = <String, double>{'2026-5-5': 4.0};

      final sifirOzet = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: 0.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 5, 15),
      );

      expect(sifirOzet.normalKazanc, 0.0);
      expect(sifirOzet.mesaiKazanc, 0.0);
      expect(sifirOzet.toplam, 0.0);
      expect(sifirOzet.bugunKadarKazanc, 0.0);

      final negatifOzet = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: -150.0,
        mesaiCarpan: -2.0,
        simdi: DateTime(2026, 5, 15),
      );

      expect(negatifOzet.normalKazanc, 0.0);
      expect(negatifOzet.mesaiKazanc, 0.0);
      expect(negatifOzet.toplam, 0.0);
      expect(negatifOzet.bugunKadarKazanc, 0.0);
    });

    test('sistem24_48 ve ozelDuzen saatleri doğru hesaplanır', () {
      final calc2448 = ShiftCalculator(baslangic, VardiyaSistemi.sistem24_48);
      final ozet2448 = hesaplaAylikMaas(
        calculator: calc2448,
        mesaiKayitlari: const {},
        ay: mayis,
        saatlikUcret: 100.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 1),
      );

      // 31 günde 11 nöbet günü * 24 saat = 264 saat
      expect(ozet2448.normalSaat, 264.0);

      final calcOzel = ShiftCalculator(
        baslangic,
        VardiyaSistemi.ozelDuzen,
        ozelDongu: const ['Gündüz|08:00-16:00', 'Gece|20:00-08:00', 'Tatil'],
      );
      final ozetOzel = hesaplaAylikMaas(
        calculator: calcOzel,
        mesaiKayitlari: const {},
        ay: mayis,
        saatlikUcret: 100.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 1),
      );

      // 10 tam döngü * (8 + 12) = 200 saat + 31. gün Gündüz (8 saat) = 208 saat
      expect(ozetOzel.normalSaat, 208.0);
    });

    test('calculator null ise hata vermeden normalSaat 0 döner', () {
      final ozet = hesaplaAylikMaas(
        calculator: null,
        mesaiKayitlari: const {'2026-5-1': 2.0},
        ay: mayis,
        saatlikUcret: 100.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 1),
      );

      expect(ozet.normalSaat, 0.0);
      expect(ozet.normalKazanc, 0.0);
      expect(ozet.mesaiSaat, 2.0);
      expect(ozet.mesaiKazanc, 300.0);
      expect(ozet.toplam, 300.0);
    });

    test('bugunKadarKazanc ay ortasında toplamdan küçük, geçmiş ayda toplama eşittir', () {
      final calc = ShiftCalculator(baslangic, VardiyaSistemi.sistem12_24);
      final mesailer = <String, double>{
        '2026-5-5': 2.0,
        '2026-5-25': 4.0,
      };

      final ayOrtasiOzet = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: 100.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 5, 15),
      );

      // İlk 15 gün = 10 çalışma günü * 12 = 120 saat + 2 saat mesai (15'inden önceki)
      expect(ayOrtasiOzet.bugunKadarKazanc, lessThan(ayOrtasiOzet.toplam));
      expect(ayOrtasiOzet.bugunKadarKazanc, 120 * 100.0 + 2 * 100.0 * 1.5);

      final gecmisAyOzet = hesaplaAylikMaas(
        calculator: calc,
        mesaiKayitlari: mesailer,
        ay: mayis,
        saatlikUcret: 100.0,
        mesaiCarpan: 1.5,
        simdi: DateTime(2026, 6, 10),
      );

      expect(gecmisAyOzet.bugunKadarKazanc, gecmisAyOzet.toplam);
    });
  });
}
