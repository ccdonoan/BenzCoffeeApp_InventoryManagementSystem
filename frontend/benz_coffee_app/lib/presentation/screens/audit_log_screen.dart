import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mock_repository.dart';

// ── Look shared by the Day / Week / Month views (from the prototype) ──
const Color _kLine = Color(0xFFE6D9D4);
const Color _kStrongLine = Color(0xFFB9A39D);
const Color _kTint = Color(0xFFF3E8E6);

/// Colour buckets used by the count chips in the Week and Month views.
enum _Bucket { added, removed, recipe, archived, production, settings }

// (background, text, tooltip label)
const Map<_Bucket, (Color, Color, String)> _bucketStyle = {
  _Bucket.added: (Color(0xFFD9F2D6), Color(0xFF2E8B3A), 'Added / increased'),
  _Bucket.removed: (Color(0xFFFFD6D6), Color(0xFFD14E43), 'Removed / decreased'),
  _Bucket.recipe: (Color(0xFFE8D9F7), Color(0xFF7B3FB5), 'Recipe changes'),
  _Bucket.archived: (Color(0xFFFFE9C2), Color(0xFFD28A00), 'Archived / other inventory'),
  _Bucket.production: (Color(0xFFD8E8FA), Color(0xFF2F6FB0), 'Production'),
  _Bucket.settings: (Color(0xFFE0E0E0), Color(0xFF666666), 'Settings'),
};

_Bucket _bucketOf(AuditLogEntry e) {
  switch (e.category) {
    case AuditCategory.settings:
      return _Bucket.settings;
    case AuditCategory.recipe:
      return _Bucket.recipe;
    case AuditCategory.production:
      return _Bucket.production;
    case AuditCategory.inventory:
      if (e.deltaType == DeltaType.positive) return _Bucket.added;
      if (e.deltaType == DeltaType.negative) return _Bucket.removed;
      return _Bucket.archived;
  }
}

Map<_Bucket, int> _count(Iterable<AuditLogEntry> items) {
  final m = {for (final b in _Bucket.values) b: 0};
  for (final e in items) {
    final b = _bucketOf(e);
    m[b] = m[b]! + 1;
  }
  return m;
}

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});
  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  String _period = 'All', _filter = 'All';
  DateTime _date = DateTime.now();
  String _query = '';
  // Days that are expanded in the Week view (today starts open, like the prototype).
  final Set<DateTime> _open = {DateUtils.dateOnly(DateTime.now())};

  bool _matches(DateTime date) {
    if (_period == 'All') return true;
    if (_period == 'Day') return DateUtils.isSameDay(date, _date);
    if (_period == 'Month') return date.year == _date.year && date.month == _date.month;
    final start = DateUtils.dateOnly(_date).subtract(Duration(days: _date.weekday - 1));
    return !date.isBefore(start) && date.isBefore(start.add(const Duration(days: 7)));
  }

  Color _color(AuditLogEntry e) {
    if (e.deltaType == DeltaType.negative) return const Color(0xFFD14E43);
    if (e.deltaType == DeltaType.positive) return const Color(0xFF27875A);
    return switch (e.category) {
      AuditCategory.production => const Color(0xFF397DB5),
      AuditCategory.settings => const Color(0xFF8164BD),
      AuditCategory.recipe => const Color(0xFFB47A36),
      AuditCategory.inventory => BenzColors.primaryBrown,
    };
  }

  IconData _icon(AuditCategory c) => switch (c) {
        AuditCategory.inventory => Icons.inventory_2_outlined,
        AuditCategory.production => Icons.local_cafe_outlined,
        AuditCategory.recipe => Icons.restaurant_menu,
        AuditCategory.settings => Icons.settings_outlined,
      };

  /// Type pill colours (background, text) – from the prototype.
  (Color, Color) _typeColors(AuditCategory c) => switch (c) {
        AuditCategory.inventory => (const Color(0xFFF3E2C7), const Color(0xFF6F4033)),
        AuditCategory.production => (const Color(0xFFD4F2D2), const Color(0xFF1F7A2A)),
        AuditCategory.recipe => (const Color(0xFFF5D5EA), const Color(0xFF8E2C8A)),
        AuditCategory.settings => (const Color(0xFFC9C9C9), const Color(0xFF444444)),
      };

  /// Change pill colours (background, text).
  (Color, Color) _changeColors(AuditLogEntry e) {
    if (e.deltaType == DeltaType.negative) return (const Color(0xFFFFD6D6), const Color(0xFFD14E43));
    if (e.deltaType == DeltaType.positive) return (const Color(0xFFD4F2D2), const Color(0xFF27875A));
    return (const Color(0xFFFFE9B5), const Color(0xFFC77700));
  }

  void _details(AuditLogEntry entry) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(children: [Icon(_icon(entry.category), color: _color(entry)), const SizedBox(width: 10), const Expanded(child: Text('Activity Details'))]),
          content: SizedBox(
              width: 440,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                _detail('Date & Time', DateFormat('MMM d, yyyy • h:mm a').format(entry.timestamp.toLocal())),
                _detail('Type', entry.badgeText),
                _detail('Description', entry.title),
                _detail('Additional Information', entry.subtitle),
                _detail('Change', entry.changeLabel),
                _detail('Reference', entry.id),
              ])),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );

  Widget _detail(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: GoogleFonts.poppins(color: BenzColors.dateColor, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        SelectableText(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      ]));

  static const _flex = [3, 2, 4, 2, 2]; // Date, Type, Description, Change, Details

  String _dateLabel() => switch (_period) {
        'Month' => DateFormat('MMMM yyyy').format(_date),
        'Week' => () {
            final start = DateUtils.dateOnly(_date).subtract(Duration(days: _date.weekday - 1));
            return '${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d, yyyy').format(start.add(const Duration(days: 6)))}';
          }(),
        _ => DateFormat('MMM d, yyyy').format(_date),
      };

  void _shift(int dir) => setState(() {
        if (_period == 'Month') {
          _date = DateTime(_date.year, _date.month + dir, 1);
        } else if (_period == 'Week') {
          _date = _date.add(Duration(days: 7 * dir));
        } else {
          _date = _date.add(Duration(days: dir));
        }
      });

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDatePickerMode: _period == 'Month' ? DatePickerMode.year : DatePickerMode.day,
      helpText: _period == 'Month' ? 'SELECT MONTH' : null,
    );
    if (d != null) {
      setState(() {
        _date = d;
        if (_period == 'All') _period = 'Day';
      });
    }
  }

  Widget _dateControl() => Row(mainAxisSize: MainAxisSize.min, children: [
        if (_period != 'All') IconButton(visualDensity: VisualDensity.compact, tooltip: 'Previous', icon: const Icon(Icons.chevron_left), onPressed: () => _shift(-1)),
        OutlinedButton.icon(
          onPressed: _pickDate,
          icon: Icon(_period == 'Month' ? Icons.calendar_view_month_outlined : Icons.calendar_month_outlined, size: 18),
          label: Text(_dateLabel()),
        ),
        if (_period != 'All') IconButton(visualDensity: VisualDensity.compact, tooltip: 'Next', icon: const Icon(Icons.chevron_right), onPressed: () => _shift(1)),
      ]);

  Widget _cell(int i, Widget child) => Expanded(flex: _flex[i], child: Center(child: child));
  static const _head = TextStyle(fontWeight: FontWeight.bold);

  // ───────────── small building blocks ─────────────

  Widget _typePill(AuditLogEntry e) {
    final (bg, fg) = _typeColors(e.category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(_icon(e.category), size: 15, color: fg),
        const SizedBox(width: 8),
        Flexible(child: Text(e.badgeText, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg))),
      ]),
    );
  }

  Widget _changePill(AuditLogEntry e) {
    final (bg, fg) = _changeColors(e);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(e.changeLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
    );
  }

  // Original View button (unchanged from the first version of this screen).
  Widget _viewButton(AuditLogEntry e) => TextButton(
        onPressed: () => _details(e),
        style: TextButton.styleFrom(minimumSize: Size.zero, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        child: const Text('View', style: TextStyle(decoration: TextDecoration.underline)),
      );

  Widget _countChip(_Bucket b, int n, {bool dim = false}) {
    final s = _bucketStyle[b]!;
    return Tooltip(
      message: s.$3,
      child: Opacity(
        opacity: dim ? 0.45 : 1,
        child: Container(
          height: 22,
          constraints: const BoxConstraints(minWidth: 24),
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(color: s.$1, borderRadius: BorderRadius.circular(12)),
          child: Center(widthFactor: 1, child: Text('$n', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: s.$2))),
        ),
      ),
    );
  }

  /// One activity row. [showDate] is false for the 2nd+ rows of a same-time group in Day view.
  Widget _logRow(AuditLogEntry e, {bool showDate = true}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(children: [
          showDate
              ? _cell(
                  0,
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(DateFormat('MMM d, yyyy').format(e.timestamp.toLocal()), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso)),
                    const SizedBox(height: 4),
                    Text(DateFormat('hh:mm a').format(e.timestamp.toLocal()), style: const TextStyle(fontSize: 11, color: BenzColors.dateColor)),
                  ]))
              : const Expanded(flex: 3, child: SizedBox()),
          _cell(1, _typePill(e)),
          _cell(
              2,
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(e.title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(e.subtitle, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: BenzColors.dateColor)),
              ])),
          _cell(3, _changePill(e)),
          _cell(4, _viewButton(e)),
        ]),
      );

  Widget _tableHead() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: const BoxDecoration(color: _kTint, borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
        child: Row(children: [
          _cell(0, const Text('Date & Time', style: _head, textAlign: TextAlign.center)),
          _cell(1, const Text('Type', style: _head, textAlign: TextAlign.center)),
          _cell(2, const Text('Description', style: _head, textAlign: TextAlign.center)),
          _cell(3, const Text('Change', style: _head, textAlign: TextAlign.center)),
          _cell(4, const Text('Details', style: _head, textAlign: TextAlign.center)),
        ]),
      );

  // ───────────── ALL DATES: flat list, newest first ─────────────

  Widget _flatList(List<AuditLogEntry> logs) {
    final sorted = [...logs]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return ListView.separated(
      itemCount: sorted.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: _kLine),
      itemBuilder: (_, i) => _logRow(sorted[i]),
    );
  }

  // ───────────── DAY VIEW: rows that share a time are grouped ─────────────

  Widget _dayList(List<AuditLogEntry> logs) {
    final sorted = [...logs]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final groups = <String, List<AuditLogEntry>>{};
    for (final e in sorted) {
      groups.putIfAbsent(DateFormat('yyyyMMddHHmm').format(e.timestamp.toLocal()), () => []).add(e);
    }
    final list = groups.values.toList();
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1.4, color: _kStrongLine),
      itemBuilder: (_, g) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [for (var i = 0; i < list[g].length; i++) _logRow(list[g][i], showDate: i == 0)]),
      ),
    );
  }

  // ───────────── WEEK VIEW: collapsible days with count chips ─────────────

  Widget _weekList(List<AuditLogEntry> logs) {
    final byDay = <DateTime, List<AuditLogEntry>>{};
    for (final e in logs) {
      byDay.putIfAbsent(DateUtils.dateOnly(e.timestamp.toLocal()), () => []).add(e);
    }
    final days = byDay.keys.toList()..sort();
    return ListView.separated(
      itemCount: days.length,
      separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1.4, color: _kStrongLine),
      itemBuilder: (_, i) {
        final items = [...byDay[days[i]]!]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        return _daySection(days[i], items);
      },
    );
  }

  Widget _daySection(DateTime day, List<AuditLogEntry> items) {
    final open = _open.contains(day);
    final title = DateFormat('EEEE, MMMM d, yyyy').format(day);
    final toggle = Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: BenzColors.primaryBrown)),
      child: Icon(open ? Icons.keyboard_arrow_down : Icons.chevron_right, size: 18, color: BenzColors.primaryBrown),
    );
    final titleText = Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso));
    final counts = _count(items);
    final chips = Wrap(
      spacing: 6,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: [for (final b in _Bucket.values) if (counts[b]! > 0) _countChip(b, counts[b]!)],
    );

    final header = InkWell(
      onTap: () => setState(() {
        if (open) {
          _open.remove(day);
        } else {
          _open.add(day);
        }
      }),
      child: Container(
        color: open ? _kTint : null,
        margin: open ? const EdgeInsets.fromLTRB(4, 4, 4, 0) : null,
        padding: EdgeInsets.symmetric(horizontal: open ? 14 : 18, vertical: open ? 16 : 20),
        child: open
            ? Row(children: [toggle, const SizedBox(width: 12), Expanded(child: titleText)])
            : Row(children: [
                Expanded(flex: 5, child: Row(children: [toggle, const SizedBox(width: 12), Flexible(child: titleText)])),
                Expanded(flex: 4, child: Center(child: Text('${items.length} Events', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: BenzColors.darkEspresso)))),
                Expanded(flex: 2, child: Center(child: chips)),
                const Expanded(flex: 2, child: SizedBox()),
              ]),
      ),
    );

    return Column(children: [
      header,
      if (open) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: [for (final e in items) _logRow(e)])),
    ]);
  }

  // ───────────── MONTH VIEW: calendar with count chips ─────────────

  Widget _monthCell(DateTime day, bool inMonth, List<AuditLogEntry> items) {
    final today = DateUtils.isSameDay(day, DateTime.now());
    final c = _count(items);
    const main = [_Bucket.added, _Bucket.removed, _Bucket.recipe, _Bucket.archived, _Bucket.production];
    final chips = <Widget>[
      for (final b in main) _countChip(b, c[b]!, dim: c[b] == 0),
      if (c[_Bucket.settings]! > 0) _countChip(_Bucket.settings, c[_Bucket.settings]!),
    ];
    return Expanded(
      child: InkWell(
        // Tapping a day jumps to that day's Day view.
        onTap: () => setState(() {
          _date = day;
          _period = 'Day';
        }),
        child: Container(
          height: 118,
          margin: today ? const EdgeInsets.all(3) : null,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: today ? Border.all(color: const Color(0xFF6F2F23), width: 2) : const Border(right: BorderSide(color: _kLine), bottom: BorderSide(color: _kLine)),
            borderRadius: today ? BorderRadius.circular(12) : null,
          ),
          child: Opacity(
            opacity: inMonth ? 1 : 0.45,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${day.day}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso)),
              const SizedBox(height: 8),
              Wrap(spacing: 4, runSpacing: 4, children: chips),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _monthView(List<AuditLogEntry> base) {
    final first = DateTime(_date.year, _date.month, 1);
    final last = DateTime(_date.year, _date.month + 1, 0);
    final gridStart = first.subtract(Duration(days: first.weekday % 7)); // weeks start on Sunday
    final weeks = (last.difference(gridStart).inDays ~/ 7) + 1;
    final byDay = <DateTime, List<AuditLogEntry>>{};
    for (final e in base) {
      byDay.putIfAbsent(DateUtils.dateOnly(e.timestamp.toLocal()), () => []).add(e);
    }
    const names = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _kLine)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
          child: Align(alignment: Alignment.centerLeft, child: Text(DateFormat('MMMM yyyy').format(_date), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF5B1F17)))),
        ),
        Container(
          color: _kTint,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [for (final n in names) Expanded(child: Center(child: Text(n, style: const TextStyle(fontWeight: FontWeight.bold, color: BenzColors.darkEspresso))))]),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(children: [
              for (var w = 0; w < weeks; w++)
                Row(children: [
                  for (var d = 0; d < 7; d++)
                    Builder(builder: (_) {
                      final day = gridStart.add(Duration(days: w * 7 + d));
                      return _monthCell(day, day.month == _date.month, byDay[DateUtils.dateOnly(day)] ?? const []);
                    }),
                ]),
            ]),
          ),
        ),
      ]),
    );
  }

  // ───────────── screen ─────────────

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: MockDataHub.instance,
      builder: (context, _) {
        final q = _query.trim().toLowerCase();
        // Category + search filters only (the period is applied separately so Month can see the whole month).
        final base = MockDataHub.instance
            .getLogs()
            .where((e) =>
                (_filter == 'All' || e.category.name == _filter) &&
                (q.isEmpty || e.title.toLowerCase().contains(q) || e.subtitle.toLowerCase().contains(q) || e.badgeText.toLowerCase().contains(q)))
            .toList();
        final logs = base.where((e) => _matches(e.timestamp.toLocal())).toList();

        Widget body;
        if (_period == 'Month') {
          body = _monthView(base);
        } else {
          body = Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              _tableHead(),
              Expanded(
                child: logs.isEmpty
                    ? const Center(child: Text('No activity for the selected filters.'))
                    : (_period == 'Week' ? _weekList(logs) : (_period == 'Day' ? _dayList(logs) : _flatList(logs))),
              ),
            ]),
          );
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // PAGE TITLE (same style as the RECIPES title)
          const Text('AUDIT LOG', style: BenzText.pageTitle),
          const SizedBox(height: 4),
          const Text('Track inventory, production, recipe and settings changes', style: BenzText.pageSubtitle),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            DropdownButton<String>(
                value: _period,
                items: ['All', 'Day', 'Week', 'Month'].map((v) => DropdownMenuItem(value: v, child: Text(v == 'All' ? 'All Dates' : v))).toList(),
                onChanged: (v) => setState(() => _period = v!)),
            const SizedBox(width: 16),
            _dateControl(),
            const SizedBox(width: 16),
            Expanded(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Search by recipe, ingredient, etc...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                          contentPadding: const EdgeInsets.symmetric(vertical: 10)),
                    ))),
            const SizedBox(width: 16),
            DropdownButton<String>(
                value: _filter,
                items: ['All', ...AuditCategory.values.map((e) => e.name)].map((v) => DropdownMenuItem(value: v, child: Text(v == 'All' ? 'All types' : '${v[0].toUpperCase()}${v.substring(1)}'))).toList(),
                onChanged: (v) => setState(() => _filter = v!)),
            const SizedBox(width: 16),
            Text('${logs.length} activities', style: const TextStyle(color: BenzColors.dateColor)),
          ]),
          const SizedBox(height: 16),
          Expanded(child: body),
        ]);
      });
}