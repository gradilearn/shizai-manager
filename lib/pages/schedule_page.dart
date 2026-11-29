import 'package:flutter/material.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));
String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime _parse(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Catatan pekerjaan mingguan: rencana dan realisasi per hari.
class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});
  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  late DateTime _week = _mondayOf(DateTime.now());
  late DateTime _selected = _dateOnly(DateTime.now());
  Map<String, List<int>> _stats = {};
  List<Rec> _tasks = [];

  @override
  void initState() {
    super.initState();
    dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    dataVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final end = DateTime(_week.year, _week.month, _week.day + 6);
    final stats = await AppDb.I.taskStats(_key(_week), _key(end));
    final tasks = await AppDb.I.listTasks(_key(_selected));
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _tasks = tasks;
    });
  }

  void _shiftWeek(int weeks) {
    setState(() {
      _week = DateTime(_week.year, _week.month, _week.day + 7 * weeks);
      _selected = DateTime(_selected.year, _selected.month, _selected.day + 7 * weeks);
    });
    _load();
  }

  void _goToday() {
    setState(() {
      _selected = _dateOnly(DateTime.now());
      _week = _mondayOf(_selected);
    });
    _load();
  }

  void _select(DateTime d) {
    setState(() => _selected = d);
    _load();
  }

  Future<void> _addOrEdit([Rec? task]) async {
    final saved = await showTaskSheet(context,
        task: task, date: task == null ? _selected : _parse(s(task['task_date'])));
    if (saved) {
      await _load();
      if (mounted) toast(context, tr('saved'));
    }
  }

  Future<void> _copyTo(Rec t) async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime(_selected.year, _selected.month, _selected.day + 1),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: tr('copy_to_date'),
    );
    if (d == null) return;
    await AppDb.I.copyTask(toInt(t['id']), _key(d));
    await _load();
    if (mounted) toast(context, tr('copied_to', [fmtDate(d)]));
  }

  Future<void> _delete(Rec t) async {
    final ok = await confirm(context,
        title: tr('delete_task'),
        message: tr('delete_task_msg', [s(t['title'])]),
        ok: tr('delete'),
        danger: true);
    if (!ok) return;
    await AppDb.I.deleteTask(toInt(t['id']));
    await _load();
    if (mounted) toast(context, tr('deleted'));
  }

  String _labelOf(Rec t) {
    final pn = s(t['p_name']);
    if (pn.isNotEmpty) return pn;
    return s(t['label']);
  }

  @override
  Widget build(BuildContext context) {
    final end = DateTime(_week.year, _week.month, _week.day + 6);
    var total = 0, done = 0;
    for (final v in _stats.values) {
      total += v[0];
      done += v[1];
    }
    final dayDone = _tasks.where((t) => toInt(t['done']) == 1).length;
    final today = _dateOnly(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('tab_schedule')),
        actions: [
          IconButton(
              tooltip: tr('today'),
              icon: const Icon(Icons.today_outlined),
              onPressed: _goToday),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addOrEdit(),
        tooltip: tr('add_task'),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Container(
          color: C.card,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          child: Column(children: [
            Row(children: [
              IconButton(
                  tooltip: tr('prev_week'),
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _shiftWeek(-1)),
              Expanded(
                child: Column(children: [
                  Text(fmtRange(_week, end),
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: C.text, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                      total == 0
                          ? tr('no_tasks')
                          : tr('week_progress', ['$done', '$total']),
                      style: TextStyle(color: C.text2, fontSize: 12)),
                ]),
              ),
              IconButton(
                  tooltip: tr('next_week'),
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _shiftWeek(1)),
            ]),
            if (total > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                      value: done / total,
                      minHeight: 6,
                      backgroundColor: C.soft,
                      color: C.steel),
                ),
              ),
            Row(children: [
              for (var i = 0; i < 7; i++) _dayChip(DateTime(_week.year, _week.month, _week.day + i), today),
            ]),
          ]),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            Expanded(
              child: Text(fmtDate(_selected),
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: C.text, fontSize: 16)),
            ),
            if (_tasks.isNotEmpty) Tag(tr('day_progress', ['$dayDone', '${_tasks.length}'])),
          ]),
        ),
        Expanded(
          child: _tasks.isEmpty
              ? EmptyState(Icons.event_note_outlined, tr('no_tasks'),
                  subtitle: tr('no_tasks_hint'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: _tasks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _taskCard(_tasks[i]),
                ),
        ),
      ]),
    );
  }

  Widget _dayChip(DateTime d, DateTime today) {
    final sel = d == _selected;
    final isToday = d == today;
    final st = _stats[_key(d)];
    final has = st != null && st[0] > 0;
    final allDone = has && st[0] == st[1];
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _select(d),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: sel ? C.navy : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isToday && !sel ? C.steel : Colors.transparent, width: 1.5),
          ),
          child: Column(children: [
            Text(tr('wd${d.weekday}'),
                style: TextStyle(
                    fontSize: 12, color: sel ? Colors.white : C.text2)),
            const SizedBox(height: 4),
            Text('${d.day}',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : C.text)),
            const SizedBox(height: 4),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: !has
                    ? Colors.transparent
                    : allDone
                        ? (sel ? Colors.white : C.steel)
                        : (sel ? const Color(0xFFB8C7DA) : C.text2),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _taskCard(Rec t) {
    final isDone = toInt(t['done']) == 1;
    final label = _labelOf(t);
    final qty = s(t['qty_text']);
    final note = s(t['note']);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
      onTap: () => _addOrEdit(t),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Checkbox(
          value: isDone,
          activeColor: C.navy,
          onChanged: (v) async {
            await AppDb.I.setTaskDone(toInt(t['id']), v ?? false);
            _load();
          },
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s(t['title']),
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDone ? C.text2 : C.text,
                      decoration: isDone ? TextDecoration.lineThrough : null)),
              if (label.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(label,
                      style: TextStyle(color: C.text2, fontSize: 13)),
                ),
              if (qty.isNotEmpty || note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 6, runSpacing: 4, children: [
                    if (qty.isNotEmpty) Tag(qty, icon: Icons.scale_outlined),
                    if (note.isNotEmpty)
                      Text(note,
                          style: TextStyle(
                              color: C.text2,
                              fontSize: 13,
                              fontStyle: FontStyle.italic)),
                  ]),
                ),
            ]),
          ),
        ),
        PopupMenuButton<String>(
          color: C.card,
          surfaceTintColor: Colors.transparent,
          onSelected: (v) {
            if (v == 'edit') {
              _addOrEdit(t);
            } else if (v == 'copy') {
              _copyTo(t);
            } else {
              _delete(t);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(tr('edit'))),
            PopupMenuItem(value: 'copy', child: Text(tr('copy_to_day'))),
            PopupMenuItem(
                value: 'delete',
                child: Text(tr('delete'), style: TextStyle(color: C.danger))),
          ],
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------ form pekerjaan

const _quickKeys = ['q1', 'q2', 'q3', 'q4', 'q5', 'q6'];

Future<bool> showTaskSheet(BuildContext context,
    {Rec? task, required DateTime date}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: C.card,
    builder: (_) => _TaskSheet(task: task, date: date),
  );
  return r ?? false;
}

class _TaskSheet extends StatefulWidget {
  const _TaskSheet({this.task, required this.date});
  final Rec? task;
  final DateTime date;
  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _qty;
  late final TextEditingController _note;
  late DateTime _date;
  int? _subId;
  String _label = '';

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _title = TextEditingController(text: s(t?['title']));
    _qty = TextEditingController(text: s(t?['qty_text']));
    _note = TextEditingController(text: s(t?['note']));
    _date = widget.date;
    if (t != null) {
      _subId = t['sub_product_id'] == null ? null : toInt(t['sub_product_id']);
      final pn = s(t['p_name']);
      _label = pn.isNotEmpty ? pn : s(t['label']);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickProduct() async {
    final r = await showDialog<Rec>(
        context: context, builder: (_) => const _SubPickerDialog());
    if (r != null) {
      setState(() {
        _subId = toInt(r['id']);
        _label = s(r['product_name']);
      });
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await AppDb.I.saveTask({
      'task_date': _key(_date),
      'title': _title.text.trim(),
      'sub_product_id': _subId,
      'label': _label,
      'qty_text': _qty.text.trim(),
      'note': _note.text.trim(),
    }, id: widget.task == null ? null : toInt(widget.task!['id']));
    bumpData();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.task == null ? tr('add_task') : tr('edit_task'),
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: C.text)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr('task')),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? tr('task_required') : null,
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (final k in _quickKeys)
                ActionChip(
                  label: Text(tr(k)),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: C.soft,
                  side: BorderSide.none,
                  onPressed: () => setState(() => _title.text = tr(k)),
                ),
            ]),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickProduct,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: tr('product_optional'),
                  suffixIcon: _subId == null
                      ? const Icon(Icons.arrow_drop_down)
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _subId = null;
                            _label = '';
                          })),
                ),
                child: Text(_label.isEmpty ? tr('choose') : _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _label.isEmpty ? C.text2 : C.text)),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _qty,
              decoration: InputDecoration(
                  labelText: tr('target_optional'), hintText: tr('target_hint')),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickDate,
              child: InputDecorator(
                decoration: InputDecoration(
                    labelText: tr('date'),
                    suffixIcon: const Icon(Icons.calendar_month_outlined)),
                child: Text(fmtDate(_date)),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('note_optional')),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: _save, child: Text(tr('save'))),
          ]),
        ),
      ),
    );
  }
}

class _SubPickerDialog extends StatefulWidget {
  const _SubPickerDialog();
  @override
  State<_SubPickerDialog> createState() => _SubPickerDialogState();
}

class _SubPickerDialogState extends State<_SubPickerDialog> {
  final _q = TextEditingController();
  List<Rec> _rows = [];

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final r = await AppDb.I.pickProducts(_q.text);
    if (mounted) setState(() => _rows = r);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      title: Text(tr('pick_product')),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(children: [
          SearchField(controller: _q, hint: tr('search'), onChanged: (_) => _run()),
          const SizedBox(height: 8),
          Expanded(
            child: _rows.isEmpty
                ? Center(
                    child: Text(tr('no_products'),
                        style: TextStyle(color: C.text2)))
                : ListView.builder(
                    itemCount: _rows.length,
                    itemBuilder: (_, i) {
                      final r = _rows[i];
                      return ListTile(
                        dense: true,
                        title: Text(s(r['product_name'])),
                        onTap: () => Navigator.pop(context, r),
                      );
                    },
                  ),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('cancel'))),
      ],
    );
  }
}
