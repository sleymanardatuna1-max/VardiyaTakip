import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants.dart';
import '../services/salary_calculator.dart';
import '../services/shift_service.dart';
import '../theme.dart';

class MaasScreen extends StatefulWidget {
  const MaasScreen({super.key});

  @override
  State<MaasScreen> createState() => _MaasScreenState();
}

class _MaasScreenState extends State<MaasScreen> {
  DateTime _currentMonth = DateTime.now();
  double _saatlikUcret = 0.0;
  double _mesaiCarpan = 1.5;
  bool _ucretTanimli = false;

  late final TextEditingController _ucretController;
  late final TextEditingController _carpanController;

  @override
  void initState() {
    super.initState();
    _ucretController = TextEditingController();
    _carpanController = TextEditingController(text: '1.5');
    _ayarlariYukle();
  }

  @override
  void dispose() {
    _ucretController.dispose();
    _carpanController.dispose();
    super.dispose();
  }

  Future<void> _ayarlariYukle() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final kayitliUcret = prefs.getDouble('saatlik_ucret');
    final kayitliCarpan = prefs.getDouble('mesai_carpan') ?? 1.5;

    setState(() {
      _mesaiCarpan = kayitliCarpan.clamp(0.0, 10.0);
      _carpanController.text = _sayiMetni(_mesaiCarpan);

      if (kayitliUcret != null && kayitliUcret > 0) {
        _ucretTanimli = true;
        _saatlikUcret = kayitliUcret.clamp(0.0, 100000.0);
        _ucretController.text = _sayiMetni(_saatlikUcret);
      } else {
        _ucretTanimli = false;
        _saatlikUcret = 0.0;
        _ucretController.text = '';
      }
    });
  }

  String _sayiMetni(double deger) {
    if (deger % 1 == 0) return deger.toInt().toString();
    return deger.toString();
  }

  String _saatMetni(double saat) {
    if (saat % 1 == 0) return saat.toInt().toString();
    return saat.toStringAsFixed(1).replaceAll('.', ',');
  }

  String _tutarFormatla(double tutar) {
    try {
      return '${NumberFormat('#,##0.00', 'tr_TR').format(tutar)} ₺';
    } catch (_) {
      final sabit = tutar.toStringAsFixed(2);
      final parcalar = sabit.split('.');
      final tam = parcalar[0];
      final ondalik = parcalar[1];
      final buffer = StringBuffer();
      for (int i = 0; i < tam.length; i++) {
        final tersIndeks = tam.length - i;
        if (i > 0 && tersIndeks % 3 == 0 && tam[i - 1] != '-') {
          buffer.write('.');
        }
        buffer.write(tam[i]);
      }
      return '${buffer.toString()},$ondalik ₺';
    }
  }

  double? _parseOndalik(String metin) {
    final temiz = metin.trim().replaceAll(',', '.');
    if (temiz.isEmpty) return null;
    final deger = double.tryParse(temiz);
    if (deger == null || deger.isNaN || deger.isInfinite) return null;
    return deger;
  }

  Future<void> _ucretDegisti(String metin) async {
    final parsed = _parseOndalik(metin);
    final gecerli = parsed != null && parsed > 0;
    final yeniUcret = gecerli ? parsed.clamp(0.0, 100000.0) : 0.0;

    setState(() {
      _ucretTanimli = gecerli;
      _saatlikUcret = yeniUcret;
    });

    if (gecerli) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('saatlik_ucret', yeniUcret);
    } else if (metin.trim().isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saatlik_ucret');
    }
  }

  Future<void> _carpanDegisti(String metin) async {
    final parsed = _parseOndalik(metin);
    final gecerli = parsed != null && parsed >= 0;
    final yeniCarpan = gecerli ? parsed.clamp(0.0, 10.0) : 0.0;

    setState(() {
      _mesaiCarpan = yeniCarpan;
    });

    if (gecerli) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('mesai_carpan', yeniCarpan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shiftService = ShiftService();
    final simdi = DateTime.now();
    final icindeBulunulanAyMi =
        _currentMonth.year == simdi.year && _currentMonth.month == simdi.month;

    final ozet = hesaplaAylikMaas(
      calculator: shiftService.calculator,
      mesaiKayitlari: shiftService.mesaiKayitlari,
      ay: _currentMonth,
      saatlikUcret: _saatlikUcret,
      mesaiCarpan: _mesaiCarpan,
      simdi: simdi,
    );

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Üst Başlık
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 40),
              Text('Maaş', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 25),

          // Ay Seçici
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: AppTheme.cardColor, borderRadius: BorderRadius.circular(15)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                  onPressed: () {
                    setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1));
                  },
                ),
                Text(
                  formatTarihTr(_currentMonth, 'MMMM yyyy'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                  onPressed: () {
                    setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Ücret ve Çarpan Girişleri
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _ucretController,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Saatlik Brüt Ücret',
                      labelStyle: const TextStyle(color: AppTheme.textGray, fontSize: 13),
                      hintText: 'Örn: 250',
                      hintStyle: TextStyle(color: AppTheme.textGray.withValues(alpha: 0.5)),
                      suffixText: '₺',
                      suffixStyle: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                      filled: true,
                      fillColor: AppTheme.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    onChanged: _ucretDegisti,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _carpanController,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Mesai Çarpanı',
                      labelStyle: const TextStyle(color: AppTheme.textGray, fontSize: 13),
                      hintText: '1.5',
                      hintStyle: TextStyle(color: AppTheme.textGray.withValues(alpha: 0.5)),
                      suffixText: '×',
                      suffixStyle: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold),
                      filled: true,
                      fillColor: AppTheme.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    onChanged: _carpanDegisti,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Tahmini Maaş Kartı veya Boş Durum
          if (!_ucretTanimli)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  Icon(Icons.payments_outlined, color: AppTheme.primaryColor.withValues(alpha: 0.8), size: 44),
                  const SizedBox(height: 12),
                  const Text(
                    'Saatlik brüt ücretini gir, tahmini brüt maaşını göreyim',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Bu ay için ${_saatMetni(ozet.normalSaat)} saat vardiya, ${_saatMetni(ozet.mesaiSaat)} saat ek mesai görünüyor.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.textGray, fontSize: 13),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.primaryColor, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tahmini Brüt Maaş',
                    style: TextStyle(color: AppTheme.textGray, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _tutarFormatla(ozet.toplam),
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 14),
                  _buildDetaySatiri(
                    'Normal çalışma (${_saatMetni(ozet.normalSaat)} saat)',
                    _tutarFormatla(ozet.normalKazanc),
                    Colors.white,
                  ),
                  const SizedBox(height: 10),
                  _buildDetaySatiri(
                    'Ek mesai (${_saatMetni(ozet.mesaiSaat)} saat × ${_sayiMetni(_mesaiCarpan)})',
                    _tutarFormatla(ozet.mesaiKazanc),
                    Colors.orangeAccent,
                  ),
                  if (icindeBulunulanAyMi) ...[
                    const SizedBox(height: 10),
                    _buildDetaySatiri(
                      'Bugüne kadar (brüt)',
                      _tutarFormatla(ozet.bugunKadarKazanc),
                      const Color(0xFF42A5F5),
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 18),
          const Text(
            'Bu tutar tahmini brüt maaştır. Vergi, SGK ve diğer kesintiler düşülmemiştir; gerçek net ele geçen tutar farklı olacaktır. İşverenin ek ödemeleri ve prim gibi kalemler dahil değildir.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textGray, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildDetaySatiri(String baslik, String tutar, Color tutarRengi) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            baslik,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          tutar,
          style: TextStyle(color: tutarRengi, fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
