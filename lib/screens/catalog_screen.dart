import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/additive.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/additive_tile.dart';
import 'additive_detail_screen.dart';

enum _Filter { all, risky, banned, colors, preservatives, sweeteners, flavor }

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final TextEditingController _controller = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static const Map<_Filter, String> _labels = <_Filter, String>{
    _Filter.all: 'Все',
    _Filter.risky: 'Риск 3–4',
    _Filter.banned: 'Не в ЕС',
    _Filter.colors: 'Красители',
    _Filter.preservatives: 'Консерванты',
    _Filter.sweeteners: 'Подсластители',
    _Filter.flavor: 'Усилители вкуса',
  };

  List<Additive> _apply(AppState state) {
    List<Additive> items = state.repository.search(_controller.text);
    switch (_filter) {
      case _Filter.all:
        break;
      case _Filter.risky:
        items = items.where((Additive a) => a.risk >= 3).toList();
        break;
      case _Filter.banned:
        items = items.where((Additive a) => a.bannedInEu).toList();
        break;
      case _Filter.colors:
        items = items.where((Additive a) => a.group == 'color').toList();
        break;
      case _Filter.preservatives:
        items = items.where((Additive a) => a.group == 'preservative').toList();
        break;
      case _Filter.sweeteners:
        items = items.where((Additive a) => a.group == 'sweetener').toList();
        break;
      case _Filter.flavor:
        items = items.where((Additive a) => a.group == 'flavor').toList();
        break;
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();
    final List<Additive> items = _apply(state);

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Каталог добавок',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Коды, группы и уровень риска',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${items.length} из ${state.repository.size}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: TextField(
                  controller: _controller,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Название, код или группа',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.inkFaint,
                    ),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _controller.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  children: _Filter.values
                      .map(
                        (_Filter f) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(_labels[f]!),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                            showCheckmark: false,
                            backgroundColor: Colors.white,
                            side: BorderSide(
                              color: _filter == f
                                  ? AppColors.brand
                                  : AppColors.line,
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _filter == f
                                  ? Colors.white
                                  : AppColors.inkSoft,
                            ),
                            selectedColor: AppColors.brand,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text(
                          'Ничего не найдено',
                          style: TextStyle(color: AppColors.inkFaint),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (BuildContext context, int index) {
                          final Additive additive = items[index];
                          return AdditiveTile(
                            additive: additive,
                            showSummary: false,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    AdditiveDetailScreen(additive: additive),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
