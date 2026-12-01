import 'package:flutter/material.dart';
import '../services/ai_service.dart';
import '../theme.dart';

class ShiftPreviewItem {
  String tur;
  TextEditingController saatController;

  ShiftPreviewItem({required this.tur, String saat = ''})
      : saatController = TextEditingController(text: saat);

  void dispose() {
    saatController.dispose();
  }
}

class ShiftPreviewScreen extends StatefulWidget {
  final List<String> initialCycle;

  const ShiftPreviewScreen({super.key, required this.initialCycle});

  @override
  State<ShiftPreviewScreen> createState() => _ShiftPreviewScreenState();
}

class _ShiftPreviewScreenState extends State<ShiftPreviewScreen> {
  final List<ShiftPreviewItem> _items = [];
  final List<String> _validTypes = const ['Gündüz', 'Akşam', 'Gece', 'Nöbet', 'Tatil'];

  @override
  void initState() {
    super.initState();
    for (final raw in widget.initialCycle) {
      if (raw.contains('|')) {
        final parts = raw.split('|');
        _items.add(ShiftPreviewItem(
          tur: parts[0].trim(),
          saat: parts.length > 1 ? parts[1].trim() : '',
        ));
      } else {
        _items.add(ShiftPreviewItem(
          tur: raw.trim(),
          saat: '',
        ));
      }
    }

    if (_items.isEmpty) {
      _items.add(ShiftPreviewItem(tur: 'Gündüz', saat: '08:00-16:00'));
    }
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _yeniGunEkle() {
    setState(() {
      _items.add(ShiftPreviewItem(tur: 'Gündüz', saat: '08:00-16:00'));
    });
  }

  void _gunSil(int index) {
    if (_items.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Döngüde en az 1 gün bulunmalıdır.')),
      );
      return;
    }
    final removed = _items.removeAt(index);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.dispose();
    });
  }

  void _onayla() {
    final List<String> result = [];

    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      final tur = item.tur.trim();
      final saat = item.saatController.text.trim();

      if (tur == 'Tatil') {
        result.add('Tatil');
      } else if (tur == 'Nöbet') {
        result.add('Nöbet');
      } else {
        if (saat.isNotEmpty) {
          final normalizedSaat = AIService.normalizeSaat(saat);
          if (normalizedSaat == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${i + 1}. gün için saat formatı geçersiz (örn: 08:00-16:00).'),
                backgroundColor: Colors.redAccent,
              ),
            );
            return;
          }
          result.add('$tur|$normalizedSaat');
        } else {
          result.add(tur);
        }
      }
    }

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgColor,
      appBar: AppBar(
        title: const Text('Çizelge Önizleme ve Düzenleme'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context, null),
        ),
        actions: [
          TextButton(
            onPressed: _onayla,
            child: const Text(
              'Onayla',
              style: TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // --- UYARI BANNERI ---
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: Colors.amber, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Yapay zekâ hata yapabilir, lütfen kontrol edin.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // --- LİSTE ---
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final shiftColor = AppTheme.getShiftColor(item.tur);
                  final isSaatsiz = item.tur == 'Tatil' || item.tur == 'Nöbet';

                  return Card(
                    color: AppTheme.cardColor,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: shiftColor.withValues(alpha: 0.3)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: shiftColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Gün ${index + 1}',
                                  style: TextStyle(
                                    color: shiftColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (_items.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                  tooltip: 'Günü Sil',
                                  onPressed: () => _gunSil(index),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Vardiya Türü Seçimi
                          Wrap(
                            spacing: 8,
                            children: _validTypes.map((type) {
                              final isSelected = item.tur == type;
                              final typeColor = AppTheme.getShiftColor(type);
                              return ChoiceChip(
                                label: Text(type),
                                selected: isSelected,
                                selectedColor: typeColor.withValues(alpha: 0.25),
                                backgroundColor: Colors.white10,
                                labelStyle: TextStyle(
                                  color: isSelected ? typeColor : Colors.white70,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 12,
                                ),
                                side: BorderSide(
                                  color: isSelected ? typeColor : Colors.white12,
                                ),
                                onSelected: (selected) {
                                  if (selected) {
                                    setState(() {
                                      item.tur = type;
                                      if (type == 'Tatil' || type == 'Nöbet') {
                                        item.saatController.text = '';
                                      } else if (item.saatController.text.isEmpty) {
                                        if (type == 'Gündüz') item.saatController.text = '08:00-16:00';
                                        if (type == 'Akşam') item.saatController.text = '16:00-00:00';
                                        if (type == 'Gece') item.saatController.text = '00:00-08:00';
                                      }
                                    });
                                  }
                                },
                              );
                            }).toList(),
                          ),

                          // Çalışma Saati Girişi (Tatil veya Nöbet değilse)
                          if (!isSaatsiz) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.access_time_rounded, color: Colors.white54, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: item.saatController,
                                    style: const TextStyle(color: Colors.white, fontSize: 14),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      hintText: '08:00-16:00',
                                      hintStyle: TextStyle(color: Colors.white24, fontSize: 13),
                                      labelText: 'Çalışma Saati (HH:mm-HH:mm)',
                                      labelStyle: TextStyle(color: AppTheme.textGray, fontSize: 12),
                                      enabledBorder: UnderlineInputBorder(
                                        borderSide: BorderSide(color: Colors.white24),
                                      ),
                                      focusedBorder: UnderlineInputBorder(
                                        borderSide: BorderSide(color: AppTheme.primaryColor),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // --- ALT BUTONLAR ---
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppTheme.bgColor,
                border: Border(top: BorderSide(color: Colors.white10)),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.textGray,
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Gün Ekle'),
                    onPressed: _yeniGunEkle,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context, null),
                    child: const Text('İptal', style: TextStyle(color: AppTheme.textGray)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: _onayla,
                    child: const Text('Onayla', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
