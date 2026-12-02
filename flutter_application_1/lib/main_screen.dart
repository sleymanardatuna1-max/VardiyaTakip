import 'package:flutter/material.dart';
import 'package:vardiya_takip/screens/home_screen.dart';
import 'package:vardiya_takip/screens/calendar_screen.dart';
import 'package:vardiya_takip/screens/stats_screen.dart';
import 'package:vardiya_takip/screens/salary_screen.dart';
import 'package:vardiya_takip/screens/settings_screen.dart';
import 'package:vardiya_takip/services/shift_service.dart';
import 'package:vardiya_takip/theme.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  DateTime _sonYenilemeZamani = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _baslangicGuncellemeleri();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final now = DateTime.now();
      if (now.difference(_sonYenilemeZamani).inHours >= 6) {
        debugPrint('MainScreen resumed: 6 saatten fazla geçti, bildirim ve widget güncelleniyor.');
        _baslangicGuncellemeleri();
      }
    }
  }

  Future<void> _baslangicGuncellemeleri() async {
    _sonYenilemeZamani = DateTime.now();
    try {
      final s = ShiftService();
      await s.widgetGuncelle();
      await s.gelecekBildirimleriKur();
    } catch (e) {
      debugPrint('MainScreen başlangıç güncellemeleri hatası: $e');
    }
  }

  // Çocuk ekranlar state değiştiğinde bunu çağırır
  void refreshAll() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      HomeScreen(onRefresh: refreshAll),
      CalendarScreen(onRefresh: refreshAll),
      // ignore: prefer_const_constructors
      StatsScreen(),
      // ignore: prefer_const_constructors
      MaasScreen(),
      SettingsScreen(onRefresh: refreshAll),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.bgColor,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, -2))],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() => _currentIndex = index);
          },
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Ana Sayfa'),
            BottomNavigationBarItem(icon: Icon(Icons.calendar_month_rounded), label: 'Takvim'),
            BottomNavigationBarItem(icon: Icon(Icons.bar_chart_rounded), label: 'İstatistik'),
            BottomNavigationBarItem(icon: Icon(Icons.payments_rounded), label: 'Maaş'),
            BottomNavigationBarItem(icon: Icon(Icons.settings_rounded), label: 'Ayarlar'),
          ],
        ),
      ),
    );
  }
}
