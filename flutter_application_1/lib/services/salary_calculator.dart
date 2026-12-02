import '../models.dart';

/// Seçili aya ait vardiya ve ek mesai kazanç özetini tutar.
class AylikMaasOzeti {
  final double normalSaat;
  final double mesaiSaat;
  final double normalKazanc;
  final double mesaiKazanc;
  final double toplam;
  final double bugunKadarKazanc;

  const AylikMaasOzeti({
    required this.normalSaat,
    required this.mesaiSaat,
    required this.normalKazanc,
    required this.mesaiKazanc,
    required this.toplam,
    required this.bugunKadarKazanc,
  });
}

double _guvenliPozitifDeger(double deger) {
  if (deger.isNaN || deger.isInfinite || deger < 0) return 0.0;
  return deger;
}

/// Verilen ay için normal vardiya saatlerini, ek mesai saatlerini ve tahmini kazancı hesaplar.
AylikMaasOzeti hesaplaAylikMaas({
  required ShiftCalculator? calculator,
  required Map<String, double> mesaiKayitlari,
  required DateTime ay,
  required double saatlikUcret,
  required double mesaiCarpan,
  DateTime? simdi,
}) {
  final guvenliUcret = _guvenliPozitifDeger(saatlikUcret);
  final guvenliCarpan = _guvenliPozitifDeger(mesaiCarpan);
  final referans = simdi ?? DateTime.now();
  final icindeBulunulanAyMi = ay.year == referans.year && ay.month == referans.month;

  final toplamGun = DateTime(ay.year, ay.month + 1, 0).day;
  double normalSaat = 0.0;
  double bugunKadarNormalSaat = 0.0;

  if (calculator != null) {
    for (int gun = 1; gun <= toplamGun; gun++) {
      final tarih = DateTime(ay.year, ay.month, gun);
      final vardiya = calculator.getShiftType(tarih);

      if (vardiya.contains('Tatil') || vardiya.contains('İstirahat') || vardiya.contains('Boş')) {
        continue;
      }

      final sure = calculator.getShiftDuration(tarih);
      normalSaat += sure;
      if (icindeBulunulanAyMi && gun <= referans.day) {
        bugunKadarNormalSaat += sure;
      }
    }
  }

  double mesaiSaat = 0.0;
  double bugunKadarMesaiSaat = 0.0;

  mesaiKayitlari.forEach((key, saat) {
    final parts = key.split('-');
    if (parts.length < 2) return;

    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year != ay.year || month != ay.month) return;

    final guvenliSaat = _guvenliPozitifDeger(saat);
    mesaiSaat += guvenliSaat;

    if (icindeBulunulanAyMi && parts.length >= 3) {
      final day = int.tryParse(parts[2]);
      if (day != null && day <= referans.day) {
        bugunKadarMesaiSaat += guvenliSaat;
      }
    }
  });

  final normalKazanc = normalSaat * guvenliUcret;
  final mesaiKazanc = mesaiSaat * guvenliUcret * guvenliCarpan;
  final toplam = normalKazanc + mesaiKazanc;

  final bugunKadarKazanc = icindeBulunulanAyMi
      ? (bugunKadarNormalSaat * guvenliUcret) + (bugunKadarMesaiSaat * guvenliUcret * guvenliCarpan)
      : toplam;

  return AylikMaasOzeti(
    normalSaat: normalSaat,
    mesaiSaat: mesaiSaat,
    normalKazanc: normalKazanc,
    mesaiKazanc: mesaiKazanc,
    toplam: toplam,
    bugunKadarKazanc: bugunKadarKazanc,
  );
}
