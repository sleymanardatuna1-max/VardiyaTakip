import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';
import '../services/shift_service.dart';

/// Bir günün vardiyasını (değişim, izin, rapor) ve ek mesaisini düzenleyen alt panel.
/// Kaydedildiğinde [onSaved] çağrılır.
Future<void> gunDuzenlePaneliAc(BuildContext context, DateTime tarih, {required VoidCallback onSaved}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.cardColor,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
    builder: (_) => _GunDuzenlePaneli(tarih: tarih, onSaved: onSaved),
  );
}

class _GunDuzenlePaneli extends StatefulWidget {
  final DateTime tarih;
  final VoidCallback onSaved;
  const _GunDuzenlePaneli({required this.tarih, required this.onSaved});

  @override
  State<_GunDuzenlePaneli> createState() => _GunDuzenlePaneliState();
}

class _GunDuzenlePaneliState extends State<_GunDuzenlePaneli> {
  ShiftService get _s => ShiftService();

  /// null = plana göre (değişiklik yok)
  String? _secilenTur;
  TimeOfDay _baslangic = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _bitis = const TimeOfDay(hour: 20, minute: 0);
  late final TextEditingController _mesaiController;
  bool _kaydediliyor = false;

  String get _mesaiKey => "${widget.tarih.year}-${widget.tarih.month}-${widget.tarih.day}";

  @override
  void initState() {
    super.initState();
    final mevcutMesai = _s.mesaiKayitlari[_mesaiKey] ?? 0.0;
    _mesaiController = TextEditingController(text: mevcutMesai > 0 ? mevcutMesai.toString() : '');

    final degisiklik = _s.calculator?.getDegisiklik(widget.tarih);
    if (degisiklik != null) {
      final parts = degisiklik.split('|');
      _secilenTur = parts[0];
      _saatleriAyarla(parts.length > 1 ? parts[1] : GunTuru.varsayilanSaat(parts[0]));
    }
  }

  @override
  void dispose() {
    _mesaiController.dispose();
    super.dispose();
  }

  void _saatleriAyarla(String aralik) {
    final match = RegExp(r'(\d{1,2}):(\d{2})\s*[-–]\s*(\d{1,2}):(\d{2})').firstMatch(aralik);
    if (match == null) return;
    _baslangic = TimeOfDay(hour: int.parse(match.group(1)!) % 24, minute: int.parse(match.group(2)!));
    _bitis = TimeOfDay(hour: int.parse(match.group(3)!) % 24, minute: int.parse(match.group(4)!));
  }

  String _saatMetni(TimeOfDay t) =>
      "${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}";

  void _turSec(String? tur) {
    setState(() {
      _secilenTur = tur;
      if (tur != null && GunTuru.saatliMi(tur)) {
        _saatleriAyarla(GunTuru.varsayilanSaat(tur));
      }
    });
  }

  Future<void> _saatSec(bool baslangicMi) async {
    final secilen = await showTimePicker(
      context: context,
      initialTime: baslangicMi ? _baslangic : _bitis,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (secilen == null) return;
    setState(() {
      if (baslangicMi) {
        _baslangic = secilen;
      } else {
        _bitis = secilen;
      }
    });
  }

  String? _degerOlustur() {
    final tur = _secilenTur;
    if (tur == null) return null;
    if (GunTuru.saatliMi(tur)) return "$tur|${_saatMetni(_baslangic)} - ${_saatMetni(_bitis)}";
    return tur;
  }

  Future<void> _kaydet() async {
    setState(() => _kaydediliyor = true);
    try {
      final yeniMesai = double.tryParse(_mesaiController.text.replaceAll(',', '.'));
      await _s.saveMesai(_mesaiKey, yeniMesai);

      final yeniDeger = _degerOlustur();
      if (yeniDeger != _s.calculator?.getDegisiklik(widget.tarih)) {
        await _s.saveGunlukDegisiklik(widget.tarih, yeniDeger);
      }
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Gün düzenleme kaydetme hatası: $e');
      if (mounted) {
        setState(() => _kaydediliyor = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kaydedilemedi, lütfen tekrar deneyin.')),
        );
      }
    }
  }

  Widget _turCipi(String? tur, String etiket, IconData ikon, Color renk) {
    final secili = _secilenTur == tur;
    return ChoiceChip(
      selected: secili,
      onSelected: (_) => _turSec(tur),
      avatar: Icon(ikon, size: 18, color: secili ? Colors.black : renk),
      label: Text(etiket),
      labelStyle: TextStyle(color: secili ? Colors.black : Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
      selectedColor: renk,
      backgroundColor: renk.withValues(alpha: 0.12),
      side: BorderSide(color: renk.withValues(alpha: 0.5)),
      showCheckmark: false,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  Widget _saatKutusu(String baslik, TimeOfDay saat, bool baslangicMi) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _saatSec(baslangicMi),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.textGray.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(baslik, style: TextStyle(color: AppTheme.textGray, fontSize: 12)),
              const SizedBox(height: 4),
              Text(_saatMetni(saat), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final planli = _s.calculator?.getPlannedShiftType(widget.tarih) ?? '';
    final planliMetin = planli.replaceAll('\n', ' ');
    final tur = _secilenTur;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 20, right: 20, top: 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                "${widget.tarih.day} ${_s.ayIsmiGetir(widget.tarih.month)} ${widget.tarih.year}",
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text('Plana göre: $planliMetin', style: TextStyle(color: AppTheme.textGray, fontSize: 13)),
            ),
            const SizedBox(height: 18),
            const Text('Bu günün vardiyası', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _turCipi(null, 'Plana göre', Icons.event_repeat, AppTheme.primaryColor),
                _turCipi(GunTuru.gunduz, 'Gündüz', Icons.wb_sunny, const Color(0xFFFFB74D)),
                _turCipi(GunTuru.aksam, 'Akşam', Icons.wb_twilight, const Color(0xFFFF8A65)),
                _turCipi(GunTuru.gece, 'Gece', Icons.nightlight_round, const Color(0xFF42A5F5)),
                _turCipi(GunTuru.nobet, 'Nöbet', Icons.local_hospital, const Color(0xFFAB47BC)),
                _turCipi(GunTuru.tatil, 'Tatil', Icons.weekend, const Color(0xFF66BB6A)),
                _turCipi(GunTuru.izin, 'Yıllık İzin', Icons.beach_access, const Color(0xFF26C6DA)),
                _turCipi(GunTuru.rapor, 'Rapor', Icons.medical_services, const Color(0xFFEF5350)),
              ],
            ),
            if (tur != null && GunTuru.saatliMi(tur)) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  _saatKutusu('Başlangıç', _baslangic, true),
                  const SizedBox(width: 10),
                  _saatKutusu('Bitiş', _bitis, false),
                ],
              ),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _mesaiController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Ek mesai (isteğe bağlı)',
                labelStyle: TextStyle(color: AppTheme.textGray),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppTheme.textGray)),
                suffixText: 'Saat',
                suffixStyle: TextStyle(color: AppTheme.textGray),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.black,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _kaydediliyor ? null : _kaydet,
              child: _kaydediliyor
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Text('KAYDET', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
