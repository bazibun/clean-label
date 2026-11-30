import 'package:flutter/material.dart';

import '../services/barcode/barcode_lookup_service.dart';
import '../services/ocr/ocr_service.dart';
import '../theme.dart';
import 'catalog_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'methodology_screen.dart';

/// Оболочка приложения: четыре раздела и адаптивная навигация.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, this.ocr, this.barcodeService});

  /// Подмена OCR-движка для тестов.
  final OcrService? ocr;

  /// Подмена поиска по штрихкоду для тестов.
  final BarcodeLookupService? barcodeService;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;

  static const List<_Destination> _destinations = <_Destination>[
    _Destination(
      id: 'home',
      label: 'Проверка',
      icon: Icons.document_scanner_outlined,
      selectedIcon: Icons.document_scanner_rounded,
    ),
    _Destination(
      id: 'catalog',
      label: 'Каталог',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    _Destination(
      id: 'history',
      label: 'История',
      icon: Icons.history_rounded,
      selectedIcon: Icons.history_rounded,
    ),
    _Destination(
      id: 'methodology',
      label: 'Методика',
      icon: Icons.science_outlined,
      selectedIcon: Icons.science_rounded,
    ),
  ];

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = <Widget>[
      HomeScreen(ocr: widget.ocr, barcodeService: widget.barcodeService),
      const CatalogScreen(),
      const HistoryScreen(),
      MethodologyScreen(embedded: true, onStartScan: () => _select(0)),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 860;
        final Widget body = IndexedStack(index: _index, children: pages);

        if (wide) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Row(
              children: <Widget>[
                NavigationRail(
                  backgroundColor: Colors.white,
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: AppColors.lime,
                  minWidth: 78,
                  leading: const Padding(
                    padding: EdgeInsets.only(bottom: 18, top: 6),
                    child: _RailLogo(),
                  ),
                  destinations: _destinations
                      .map(
                        (_Destination d) => NavigationRailDestination(
                          icon: Icon(d.icon, color: AppColors.inkSoft),
                          selectedIcon: Icon(
                            d.selectedIcon,
                            color: AppColors.brand,
                          ),
                          label: Text(d.label),
                        ),
                      )
                      .toList(growable: false),
                ),
                const VerticalDivider(width: 1, color: AppColors.line),
                Expanded(child: body),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            height: 70,
            backgroundColor: Colors.white,
            indicatorColor: AppColors.lime,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: _destinations
                .map(
                  (_Destination d) => NavigationDestination(
                    key: ValueKey<String>('tab-${d.id}'),
                    icon: Icon(d.icon, color: AppColors.inkSoft),
                    selectedIcon: Icon(d.selectedIcon, color: AppColors.brand),
                    label: d.label,
                  ),
                )
                .toList(growable: false),
          ),
        );
      },
    );
  }
}

class _Destination {
  const _Destination({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _RailLogo extends StatelessWidget {
  const _RailLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.brand, AppColors.teal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(Icons.eco_outlined, color: Colors.white, size: 24),
    );
  }
}
