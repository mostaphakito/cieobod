import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

late Map<String, dynamic> cfg;

Color hexColor(dynamic h, Color fallback) {
  try {
    final s = h.toString().replaceFirst('#', '');
    return Color(int.parse('FF$s', radix: 16));
  } catch (_) {
    return fallback;
  }
}

String tr(String k) {
  const ar = {
    'add': 'إضافة', 'save': 'حفظ', 'cancel': 'إلغاء', 'delete': 'حذف',
    'search': 'بحث', 'all': 'الكل', 'empty': 'لا توجد عناصر بعد. اضغط + للإضافة.',
    'confirm': 'تأكيد الحذف؟', 'total': 'المجموع', 'count': 'العدد', 'done': 'المنجز',
  };
  const en = {
    'add': 'Add', 'save': 'Save', 'cancel': 'Cancel', 'delete': 'Delete',
    'search': 'Search', 'all': 'All', 'empty': 'Nothing here yet. Tap + to add.',
    'confirm': 'Delete this item?', 'total': 'Total', 'count': 'Count', 'done': 'Done',
  };
  final isAr = (cfg['language'] ?? 'ar') == 'ar';
  return (isAr ? ar : en)[k] ?? k;
}

String fmtNum(double d) => d == d.roundToDouble() ? d.toInt().toString() : d.toStringAsFixed(2);

Map<String, dynamic> get col => (cfg['collection'] as Map).cast<String, dynamic>();
List<Map<String, dynamic>> get fields =>
    (col['fields'] as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
List<String> get cats => ((col['categories'] ?? []) as List).map((e) => e.toString()).toList();
int get checkIdx => fields.indexWhere((f) => f['type'] == 'checkbox');
int get numIdx => fields.indexWhere((f) => f['type'] == 'number');
Color get accentColor => hexColor(cfg['accent_color'], Colors.amber);
double get radius => cfg['corner_style'] == 'sharp' ? 4.0 : 16.0;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  cfg = jsonDecode(utf8.decode(base64Decode(kConfigB64))) as Map<String, dynamic>;
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = hexColor(cfg['primary_color'], Colors.blue);
    final mode = cfg['theme_mode'] == 'dark'
        ? ThemeMode.dark
        : (cfg['theme_mode'] == 'system' ? ThemeMode.system : ThemeMode.light);
    final isAr = (cfg['language'] ?? 'ar') == 'ar';
    ThemeData mk(Brightness b) => ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: b),
        );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: (cfg['app_name'] ?? 'App').toString(),
      locale: Locale(isAr ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: mk(Brightness.light),
      darkTheme: mk(Brightness.dark),
      themeMode: mode,
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Map<String, dynamic>> items = [];
  String query = '';
  String catFilter = '';
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('items');
    if (raw != null) {
      try {
        items = (jsonDecode(raw) as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
      } catch (_) {}
    }
    if (mounted) setState(() => loaded = true);
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('items', jsonEncode(items));
  }

  Future<void> _openForm([Map<String, dynamic>? item]) async {
    final res = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ItemForm(item: item),
      ),
    );
    if (res == null) return;
    setState(() {
      if (item == null) {
        items.insert(0, {
          'id': DateTime.now().millisecondsSinceEpoch,
          'cat': res['cat'],
          'vals': res['vals'],
        });
      } else {
        item['cat'] = res['cat'];
        item['vals'] = res['vals'];
      }
    });
    await _save();
  }

  Future<void> _confirmDelete(Map<String, dynamic> it) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('delete'))),
        ],
      ),
    );
    if (ok == true) {
      setState(() => items.remove(it));
      await _save();
    }
  }

  List<Map<String, dynamic>> get shown {
    return items.where((it) {
      if (catFilter.isNotEmpty && it['cat'] != catFilter) return false;
      if (query.isNotEmpty) {
        final vals = it['vals'] as List;
        final hay = vals.where((v) => v is String).join(' ').toLowerCase();
        if (!hay.contains(query.toLowerCase())) return false;
      }
      return true;
    }).toList();
  }

  String _valueText(int i, dynamic v) {
    if (v == null || v == '') return '';
    final type = fields[i]['type'];
    if (type == 'checkbox') return '';
    if (type == 'number' && v is num) {
      return '${fmtNum(v.toDouble())} ${col['number_unit'] ?? ''}'.trim();
    }
    return v.toString();
  }

  Widget _card(Map<String, dynamic> it) {
    final vals = it['vals'] as List;
    final f = fields;
    final title = vals.isNotEmpty ? (vals[0] ?? '').toString() : '';
    final lines = <String>[];
    for (var i = 1; i < f.length && i < vals.length; i++) {
      final t = _valueText(i, vals[i]);
      if (t.isEmpty) continue;
      final type = f[i]['type'];
      lines.add((type == 'note' || type == 'choice') ? t : '${f[i]['label']}: $t');
    }
    final c = (it['cat'] ?? '').toString();
    if (c.isNotEmpty) lines.add('# $c');
    final ci = checkIdx;
    final done = ci >= 0 && ci < vals.length && vals[ci] == true;
    final big = cfg['layout'] == 'cards';
    return Card(
      elevation: big ? 3 : 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: () => _openForm(it),
        child: Padding(
          padding: EdgeInsets.all(big ? 16 : 8),
          child: Row(
            children: [
              if (ci >= 0)
                Checkbox(
                  value: done,
                  onChanged: (v) {
                    setState(() {
                      vals[ci] = v ?? false;
                    });
                    _save();
                  },
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: big ? 18 : 16,
                        fontWeight: FontWeight.w600,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    for (final l in lines) Text(l, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _confirmDelete(it)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stats() {
    final chips = <Widget>[Chip(label: Text('${tr('count')}: ${items.length}'))];
    final ni = numIdx;
    if (ni >= 0) {
      double sum = 0;
      for (final it in items) {
        final v = it['vals'] as List;
        if (ni < v.length && v[ni] is num) sum += (v[ni] as num).toDouble();
      }
      chips.add(Chip(label: Text('${tr('total')}: ${fmtNum(sum)} ${col['number_unit'] ?? ''}'.trim())));
    }
    final ci = checkIdx;
    if (ci >= 0) {
      final d = items.where((it) {
        final v = it['vals'] as List;
        return ci < v.length && v[ci] == true;
      }).length;
      chips.add(Chip(label: Text('${tr('done')}: $d')));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Wrap(spacing: 8, children: chips),
    );
  }

  Widget _chip(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: catFilter == value,
        onSelected: (_) => setState(() => catFilter = value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = shown;
    return Scaffold(
      appBar: AppBar(title: Text((cfg['app_name'] ?? '').toString())),
      floatingActionButton: FloatingActionButton(
        backgroundColor: accentColor,
        foregroundColor: Colors.black87,
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (col['enable_search'] == true)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: tr('search'),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => query = v),
                    ),
                  ),
                if (cats.isNotEmpty)
                  SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: [
                        _chip(tr('all'), ''),
                        for (final c in cats) _chip(c, c),
                      ],
                    ),
                  ),
                if (col['show_stats'] == true) _stats(),
                Expanded(
                  child: list.isEmpty
                      ? Center(child: Text(tr('empty')))
                      : ListView(children: [for (final it in list) _card(it)]),
                ),
              ],
            ),
    );
  }
}

class ItemForm extends StatefulWidget {
  final Map<String, dynamic>? item;
  const ItemForm({super.key, this.item});
  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  late List<dynamic> vals;
  late List<TextEditingController> ctrls;
  String cat = '';

  @override
  void initState() {
    super.initState();
    final f = fields;
    final old = widget.item == null ? <dynamic>[] : (widget.item!['vals'] as List);
    vals = List<dynamic>.generate(
      f.length,
      (i) => i < old.length ? old[i] : (f[i]['type'] == 'checkbox' ? false : ''),
    );
    ctrls = List<TextEditingController>.generate(f.length, (i) {
      final type = f[i]['type'];
      final v = vals[i];
      var text = '';
      if (type == 'text' || type == 'note' || type == 'number') {
        text = v is num ? fmtNum(v.toDouble()) : (v ?? '').toString();
      }
      return TextEditingController(text: text);
    });
    cat = (widget.item?['cat'] ?? (cats.isNotEmpty ? cats.first : '')).toString();
  }

  @override
  void dispose() {
    for (final c in ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final f = fields;
    final out = <dynamic>[];
    for (var i = 0; i < f.length; i++) {
      final type = f[i]['type'];
      if (type == 'text' || type == 'note') {
        out.add(ctrls[i].text.trim());
      } else if (type == 'number') {
        out.add(num.tryParse(ctrls[i].text.trim().replaceAll(',', '.')) ?? '');
      } else {
        out.add(vals[i]);
      }
    }
    if (out.isEmpty || out[0].toString().isEmpty) return;
    Navigator.pop(context, {'cat': cat, 'vals': out});
  }

  @override
  Widget build(BuildContext context) {
    final f = fields;
    final children = <Widget>[];
    for (var i = 0; i < f.length; i++) {
      final type = f[i]['type'];
      final label = f[i]['label'].toString();
      if (type == 'text' || type == 'note' || type == 'number') {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: ctrls[i],
            maxLines: type == 'note' ? 4 : 1,
            keyboardType: type == 'number'
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
        ));
      } else if (type == 'date') {
        final cur = (vals[i] ?? '').toString();
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today),
            label: Text(cur.isEmpty ? label : '$label: $cur'),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (d != null) {
                setState(() {
                  vals[i] = d.toIso8601String().substring(0, 10);
                });
              }
            },
          ),
        ));
      } else if (type == 'checkbox') {
        children.add(SwitchListTile(
          title: Text(label),
          value: vals[i] == true,
          onChanged: (v) => setState(() {
            vals[i] = v;
          }),
        ));
      } else if (type == 'choice') {
        final opts = ((f[i]['options'] ?? []) as List).map((e) => e.toString()).toList();
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              Wrap(
                spacing: 8,
                children: [
                  for (final o in opts)
                    ChoiceChip(
                      label: Text(o),
                      selected: vals[i] == o,
                      onSelected: (_) => setState(() {
                        vals[i] = o;
                      }),
                    ),
                ],
              ),
            ],
          ),
        ));
      }
    }
    if (cats.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Wrap(
          spacing: 8,
          children: [
            for (final c in cats)
              ChoiceChip(
                label: Text(c),
                selected: cat == c,
                onSelected: (_) => setState(() {
                  cat = c;
                }),
              ),
          ],
        ),
      ));
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...children,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('cancel')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(onPressed: _submit, child: Text(tr('save'))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
