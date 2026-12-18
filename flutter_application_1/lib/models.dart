enum VardiyaSistemi {
  sistem12_24, // 1 Gündüz, 1 Gece, 1 Tatil
  sistem12_36, // 1 Gündüz, 1 Gece, 2 Tatil
  sistem24_48, // 24 Saat Nöbet, 2 Tatil
  // ignore: constant_identifier_names
  ikiGunduz_ikiGece_ikiTatil, // 2 Gündüz, 2 Gece, 2 Tatil
  ozelDuzen // ÖZEL SİSTEM (Saat destekli)
}

/// Tek bir güne elle atanabilecek vardiya türleri.
/// Çalışma türleri saat aralığı taşır; diğerleri izin günüdür.
class GunTuru {
  static const String gunduz = 'Gündüz';
  static const String aksam = 'Akşam';
  static const String gece = 'Gece';
  static const String nobet = 'Nöbet';
  static const String tatil = 'Tatil';
  static const String izin = 'Yıllık İzin';
  static const String rapor = 'Raporlu';

  static const List<String> hepsi = [gunduz, aksam, gece, nobet, tatil, izin, rapor];

  /// Saat aralığı seçilebilen çalışma türleri (Nöbet sabit 24 saattir).
  static bool saatliMi(String tur) => tur == gunduz || tur == aksam || tur == gece;

  static String varsayilanSaat(String tur) {
    switch (tur) {
      case aksam:
        return '16:00 - 00:00';
      case gece:
        return '20:00 - 08:00';
      default:
        return '08:00 - 20:00';
    }
  }
}

class ShiftCalculator {
  DateTime initialDayShift;
  VardiyaSistemi sistem;
  List<String> ozelDongu;
  bool donguTekrarEtsin;

  /// Döngüyü tek tek günler için ezen elle girilmiş değişiklikler.
  /// Anahtar: [gunKey] ("yyyy-MM-dd"), değer: "Tür" veya "Tür|HH:mm - HH:mm".
  Map<String, String> gunlukDegisiklikler;

  ShiftCalculator(
    this.initialDayShift,
    this.sistem, {
    this.ozelDongu = const [],
    this.donguTekrarEtsin = true,
    Map<String, String>? gunlukDegisiklikler,
  }) : gunlukDegisiklikler = gunlukDegisiklikler ?? {};

  static String gunKey(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  /// Günde elle girilmiş bir değişiklik varsa ham değerini döndürür.
  String? getDegisiklik(DateTime targetDate) => gunlukDegisiklikler[gunKey(targetDate)];

  bool degisiklikVarMi(DateTime targetDate) => gunlukDegisiklikler.containsKey(gunKey(targetDate));

  /// Elle girilmiş değişikliği ekranda kullanılan vardiya metnine çevirir.
  static String degisiklikMetni(String deger) {
    final parts = deger.split('|');
    final tur = parts[0];
    if (tur == GunTuru.nobet) return "24 Saat\nNöbet";
    if (tur == GunTuru.tatil) return "Tatil\n(İstirahat)";
    if (tur == GunTuru.izin) return "Yıllık İzin\n(İstirahat)";
    if (tur == GunTuru.rapor) return "Raporlu\n(İstirahat)";
    final saat = parts.length > 1 && parts[1].trim().isNotEmpty ? parts[1] : GunTuru.varsayilanSaat(tur);
    return "$tur\n($saat)";
  }

  /// Elle değişiklikler hesaba katılarak günün vardiyası.
  String getShiftType(DateTime targetDate) {
    final degisiklik = getDegisiklik(targetDate);
    if (degisiklik != null) return degisiklikMetni(degisiklik);
    return getPlannedShiftType(targetDate);
  }

  /// Yalnızca döngüye göre planlanan vardiya (elle değişiklikler yok sayılır).
  String getPlannedShiftType(DateTime targetDate) {
    DateTime start = DateTime.utc(initialDayShift.year, initialDayShift.month, initialDayShift.day);
    DateTime target = DateTime.utc(targetDate.year, targetDate.month, targetDate.day);
    int difference = target.difference(start).inDays;

    if (sistem == VardiyaSistemi.ozelDuzen) {
      if (ozelDongu.isEmpty) return "Tatil\n(İstirahat)";

      int cycleLength = ozelDongu.length;

      // Eğer döngünün tekrar etmesi istenmiyorsa, döngü aralığı dışı "Boş" döner
      if (!donguTekrarEtsin && (difference < 0 || difference >= cycleLength)) {
        return "Boş\n(Veri Yok)";
      }

      int cycle = (difference % cycleLength + cycleLength) % cycleLength;
      String shiftData = ozelDongu[cycle];

      if (shiftData.contains('|')) {
        List<String> parts = shiftData.split('|');
        return "${parts[0]}\n(${parts[1]})"; // E.g., Gündüz\n(08:00 - 16:00)
      } else {
        if (shiftData == "Gündüz") return "Gündüz\n(08:00 - 16:00)";
        if (shiftData == "Akşam") return "Akşam\n(16:00 - 00:00)";
        if (shiftData == "Gece") return "Gece\n(00:00 - 08:00)";
        if (shiftData == "Nöbet") return "24 Saat\nNöbet";
        return "Tatil\n(İstirahat)";
      }
    }

    switch (sistem) {
      case VardiyaSistemi.sistem12_24:
        int cycle = (difference % 3 + 3) % 3;
        if (cycle == 0) return "Gündüz\n(08:00 - 20:00)";
        if (cycle == 1) return "Gece\n(20:00 - 08:00)";
        return "Tatil\n(İstirahat)";

      case VardiyaSistemi.sistem12_36:
        int cycle = (difference % 4 + 4) % 4;
        if (cycle == 0) return "Gündüz\n(08:00 - 20:00)";
        if (cycle == 1) return "Gece\n(20:00 - 08:00)";
        return "Tatil\n(İstirahat)";

      case VardiyaSistemi.sistem24_48:
        int cycle = (difference % 3 + 3) % 3;
        if (cycle == 0) return "24 Saat\nNöbet";
        return "Tatil\n(İstirahat)";

      case VardiyaSistemi.ikiGunduz_ikiGece_ikiTatil:
        int cycle = (difference % 6 + 6) % 6;
        if (cycle == 0 || cycle == 1) return "Gündüz\n(08:00 - 20:00)";
        if (cycle == 2 || cycle == 3) return "Gece\n(20:00 - 08:00)";
        return "Tatil\n(İstirahat)";

      default:
        return "Tatil\n(İstirahat)";
    }
  }

  String getShiftNameOnly(DateTime targetDate) {
    String fullShift = getShiftType(targetDate);
    return fullShift.split('\n')[0];
  }

  double getShiftDuration(DateTime targetDate) {
    String shift = getShiftType(targetDate);
    if (shift.contains('Tatil') || shift.contains('İstirahat') || shift.contains('Boş')) {
      return 0.0;
    }

    // Elle değiştirilmiş günlerde sistemin sabit süresi değil, girilen saat aralığı geçerlidir.
    final elleDegismis = degisiklikVarMi(targetDate);

    if (!elleDegismis &&
        (sistem == VardiyaSistemi.sistem12_24 ||
            sistem == VardiyaSistemi.sistem12_36 ||
            sistem == VardiyaSistemi.ikiGunduz_ikiGece_ikiTatil)) {
      return 12.0;
    }

    if ((!elleDegismis && sistem == VardiyaSistemi.sistem24_48) || shift.contains('Nöbet')) {
      return 24.0;
    }

    final match = RegExp(r'(\d{1,2}):(\d{2})\s*[-–]\s*(\d{1,2}):(\d{2})').firstMatch(shift);
    if (match != null) {
      int h1 = int.parse(match.group(1)!);
      int m1 = int.parse(match.group(2)!);
      int h2 = int.parse(match.group(3)!);
      int m2 = int.parse(match.group(4)!);

      int startMinutes = h1 * 60 + m1;
      int endMinutes = h2 * 60 + m2;

      if (endMinutes <= startMinutes) {
        endMinutes += 24 * 60;
      }

      return (endMinutes - startMinutes) / 60.0;
    }

    if (shift.contains('Nöbet')) return 24.0;
    return 8.0;
  }
}
