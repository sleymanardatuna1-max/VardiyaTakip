import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main_screen.dart';
import '../models.dart';
import '../services/ai_service.dart';
import '../services/shift_extraction_helper.dart';
import '../services/shift_service.dart';
import '../services/analytics_service.dart';
import '../constants.dart';
import '../theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final ShiftService _shiftService = ShiftService();
  bool _yukleniyor = false;

  // Manuel seçim durumu
  VardiyaSistemi _secilenSistem = VardiyaSistemi.sistem12_24;
  DateTime _secilenTarih = DateTime.now();

  Future<void> _onboardingTamamlaVeGec() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_tamam', true);
    await _shiftService.bildirimIzniniIste();
    await _shiftService.widgetGuncelle();
    await _shiftService.gelecekBildirimleriKur();

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainScreen()),
      );
    }
  }

  Future<void> _fotograftanBaslat() async {
    await ShiftExtractionHelper.baslat(
      context: context,
      shiftService: _shiftService,
      onLoadingChanged: (loading) {
        if (mounted) setState(() => _yukleniyor = loading);
      },
      onCompleted: () async {
        await AnalyticsService.logOnboardingTamam('foto');
        await _onboardingTamamlaVeGec();
      },
    );
  }

  void _manuelSecimModaliniAc() {
    DateTime geciciTarih = _secilenTarih;
    VardiyaSistemi geciciSistem = _secilenSistem;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 25,
                right: 25,
                top: 25,
                bottom: MediaQuery.of(context).viewInsets.bottom + 25,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vardiya Sisteminizi Seçin',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 20),

                  // 1. Sistem Açılır Menüsü
                  Text('1. Sistem Türü', style: TextStyle(color: AppTheme.textGray, fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<VardiyaSistemi>(
                        isExpanded: true,
                        dropdownColor: AppTheme.cardColor,
                        value: geciciSistem,
                        items: VardiyaSistemi.values.map((sistem) {
                          return DropdownMenuItem(
                            value: sistem,
                            child: Text(_shiftService.sistemAdiGetir(sistem), style: const TextStyle(color: Colors.white)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setModalState(() => geciciSistem = val);
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 2. Başlangıç Tarihi
                  Text('2. Döngü Başlangıç Tarihi', style: TextStyle(color: AppTheme.textGray, fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () async {
                      final DateTime? secilen = await showDatePicker(
                        context: context,
                        initialDate: geciciTarih,
                        firstDate: DateTime(2023),
                        lastDate: DateTime(2040),
                        helpText: 'DÖNGÜ BAŞLANGIÇ GÜNÜNÜ SEÇİN',
                        cancelText: 'İPTAL',
                        confirmText: 'SEÇ',
                      );
                      if (secilen != null) {
                        setModalState(() => geciciTarih = secilen);
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            formatTarihTr(geciciTarih),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                          const Icon(Icons.calendar_today, size: 18, color: AppTheme.primaryColor),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Kaydet Butonu
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        setState(() {
                          _secilenSistem = geciciSistem;
                          _secilenTarih = geciciTarih;
                          _yukleniyor = true;
                        });
                        await _shiftService.saveSettings(geciciTarih, geciciSistem, []);
                        await AnalyticsService.logOnboardingTamam('manuel');
                        await _onboardingTamamlaVeGec();
                      },
                      child: const Text(
                        'Kaydet ve Başla',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _atlaVeDevamEt() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_tamam', true);
    await AnalyticsService.logOnboardingTamam('atla');
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgColor,
      body: SafeArea(
        child: _yukleniyor
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppTheme.primaryColor),
                    SizedBox(height: 16),
                    Text(
                      'Vardiya takviminiz hazırlanıyor...',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                child: Column(
                  children: [
                    const Spacer(),

                    // İkon ve Başlık
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.4), width: 2),
                      ),
                      child: const Icon(Icons.schedule_rounded, size: 44, color: AppTheme.primaryColor),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Vardiya Takip\'e Hoş Geldiniz',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Vardiya düzeninizi kolayca takip edebilmek için sisteminizi belirleyin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.white70, height: 1.4),
                    ),

                    const SizedBox(height: 36),

                    // Seçenek A: Çizelge Fotoğrafını Tara (AIService.isAvailable ise)
                    if (AIService.isAvailable) ...[
                      _buildOptionCard(
                        icon: Icons.camera_alt_rounded,
                        title: 'Çizelge Fotoğrafını Tara',
                        subtitle: 'Fotoğrafı yükleyin, vardiyalarınızı yapay zeka takviminize otomatik çıkarsın.',
                        color: AppTheme.primaryColor,
                        onTap: _fotograftanBaslat,
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Seçenek B: Manuel Seçim
                    _buildOptionCard(
                      icon: Icons.tune_rounded,
                      title: 'Vardiya Sistemimi Kendim Seçeyim',
                      subtitle: '12/24, 12/36, 24/48, 2\'li düzen veya özel sistem arasından seçin.',
                      color: const Color(0xFF42A5F5),
                      onTap: _manuelSecimModaliniAc,
                    ),

                    const Spacer(),

                    // Atla Seçeneği
                    TextButton(
                      onPressed: _atlaVeDevamEt,
                      child: const Text(
                        'Şimdilik Atla',
                        style: TextStyle(color: Colors.white54, fontSize: 14, decoration: TextDecoration.underline),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildOptionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: AppTheme.textGray, height: 1.3),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}
