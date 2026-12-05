import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../widgets/entry_tile.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  var _type = 'expense';
  late final _categories =
      (widget.db.select(widget.db.categories)..orderBy([
            (c) => OrderingTerm(expression: c.sortOrder),
            (c) => OrderingTerm(expression: c.id),
          ]))
          .watch();

  Future<void> _edit(Category? old, int count) async {
    var name = old?.name ?? '';
    var icon = old?.icon ?? 'dots';
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(old == null ? 'Kategori baru' : 'Ubah kategori'),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(
                      labelText: 'Nama kategori',
                    ),
                    onChanged: (v) => name = v,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    children: [
                      for (final MapEntry(:key, :value)
                          in categoryIcons.entries)
                        IconButton(
                          tooltip: 'Ikon $key',
                          isSelected: key == icon,
                          color: key == icon ? accent : muted,
                          icon: Icon(value),
                          onPressed: () => setDialog(() => icon = key),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (save != true || name.trim().isEmpty) return;
    final db = widget.db;
    if (old == null) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              name: name.trim(),
              type: _type,
              icon: icon,
              sortOrder: Value(count),
            ),
          );
    } else {
      await (db.update(db.categories)..where((c) => c.id.equals(old.id))).write(
        CategoriesCompanion(name: Value(name.trim()), icon: Value(icon)),
      );
    }
  }

  Future<void> _archive(Category category, List<Category> list) async {
    if (!category.archived && list.where((c) => !c.archived).length == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal satu kategori harus aktif')),
      );
      return;
    }
    final db = widget.db;
    await (db.update(db.categories)..where((c) => c.id.equals(category.id)))
        .write(CategoriesCompanion(archived: Value(!category.archived)));
  }

  // The record form shows most-used first; this order breaks ties.
  Future<void> _reorder(List<Category> list, int from, int to) async {
    final db = widget.db;
    final ids = [for (final c in list) c.id];
    ids.insert(to, ids.removeAt(from));
    await db.transaction(() async {
      for (final (i, id) in ids.indexed) {
        await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
          CategoriesCompanion(sortOrder: Value(i)),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _categories,
    builder: (context, snapshot) {
      final list = [
        for (final c in snapshot.data ?? <Category>[])
          if (c.type == _type) c,
      ];
      return Scaffold(
        appBar: AppBar(
          title: const Text('Kategori'),
          backgroundColor: background,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(null, list.length),
          label: const Text('+ Kategori'),
        ),
        body: Column(
          children: [
            SegmentedButton(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Pengeluaran')),
                ButtonSegment(value: 'income', label: Text('Pemasukan')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            Expanded(
              child: ReorderableListView(
                padding: const EdgeInsets.only(bottom: 90),
                onReorderItem: (from, to) => _reorder(list, from, to),
                children: [
                  for (final c in list)
                    ListTile(
                      key: ValueKey(c.id),
                      leading: IconBadge(
                        categoryIcons[c.icon] ?? Icons.more_horiz,
                      ),
                      title: Text(c.name),
                      subtitle: c.archived ? const Text('Diarsipkan') : null,
                      onTap: () => _edit(c, list.length),
                      trailing: Padding(
                        padding: const EdgeInsets.only(right: 24),
                        child: IconButton(
                          tooltip: c.archived ? 'Aktifkan' : 'Arsipkan',
                          icon: Icon(
                            c.archived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                          ),
                          onPressed: () => _archive(c, list),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
