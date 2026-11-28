
import 'dart:math' as math;
import 'package:flutter/gestures.dart' show GestureBinding, PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/mock_repository.dart';
import 'dart:ui' as ui;

// ── Shared look for the Reports screen ──
const Color _kInStock = Color(0xFF43A047);
const Color _kLowStock = Color(0xFFF9A825);
const Color _kOutStock = Color(0xFFE53935);

const Map<String, Color> _kCategoryColors = {
  'Ingredients': Color(0xFFE0A030),
  'Materials': Color(0xFF4A90C2),
};

/// One style for every section title on the screen.
const TextStyle _kSectionTitle = TextStyle(
  fontSize: 21,
  fontWeight: FontWeight.bold,
  color: BenzColors.darkEspresso,
);

const TextStyle _kSectionSub = TextStyle(
  fontSize: 14,
  color: BenzColors.dateColor,
);

const Map<int, String> _kRanges = {
  7: 'Last 7 days',
  30: 'Last 30 days',
  90: 'Last 90 days',
  180: 'Last 180 days',
  365: 'Last 1 Year',
};

String _fmtNum(num value) => value.toStringAsFixed(
      value.toDouble() == value.toDouble().roundToDouble() ? 0 : 2,
    );

Widget _sectionHeader(String title, String subtitle, {Widget? trailing}) =>
    SizedBox(
      height: 58,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _kSectionTitle),
                Text(subtitle, style: _kSectionSub),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int _days = 30;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    MockDataHub.instance.loadReports(days: _days);
  }

  // true while the pointer is over the Ingredients Usage list:
  // the page itself must not scroll then.
  final ValueNotifier<bool> _lockPage = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _lockPage.dispose();
    super.dispose();
  }

  String _number(num value) => value.toStringAsFixed(
        value.toDouble() == value.toDouble().roundToDouble() ? 0 : 2,
      );

  DateTime get _start {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - (_days - 1));
  }

  Future<void> _export(MockDataHub hub) async {
    if (_exporting) return;
    setState(() => _exporting = true);

    try {
      final report = hub.getReports();

      final summary =
          report['summary'] as Map<String, dynamic>? ?? {};

      final production =
          report['production_over_time'] as Map<String, dynamic>? ?? {};

      final productionData =
          production['data'] as List<dynamic>? ?? [];

      final usageData =
          report['ingredient_usage'] as Map<String, dynamic>? ?? {};

      final usageItems =
          (usageData['items'] as List<dynamic>? ?? [])
              .map(
                (item) => _ReportUsageItem.fromJson(
                  item as Map<String, dynamic>,
                ),
              )
              .toList();

      final categoryData =
          report['stock_by_category'] as List<dynamic>? ?? [];

      final total =
          (summary['total_production'] as num?)?.toInt() ?? 0;

      final low =
          (summary['low_stock_items'] as num?)?.toInt() ?? 0;

      final lineItems =
          (report['production_line_items'] as num?)?.toInt() ?? 0;

      final doc = pw.Document();

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (_) => [
            pw.Text(
              'BENZ COFFEE',
              style: pw.TextStyle(
                fontSize: 13,
                color: PdfColors.brown,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Reports & Statistics',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'Last $_days days | Generated ${DateFormat('MMM d, yyyy h:mm a').format(DateTime.now())}',
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Total production: $total units    |    Low / out of stock: $low items',
            ),
            pw.SizedBox(height: 20),

            pw.Text(
              'Production Over Time',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Units produced'],
              data: productionData.map((item) {
                final date = item['date']?.toString() ?? '';
                final units =
                    (item['units'] as num?)?.toInt() ?? 0;
                return [date, '$units'];
              }).toList(),
            ),

            pw.SizedBox(height: 18),
            pw.Text(
              'Ingredients Usage',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'Usage is shown separately for each ingredient and unit.',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.TableHelper.fromTextArray(
              headers: [
                'Items',
                'Used',
                'Unit',
                'Current stock',
                'Status',
              ],
              data: usageItems.map((i) => [
                i.category.trim().isEmpty
                    ? i.name
                    : '${i.name}\n${i.category}',
                _number(i.used),
                i.unit,
                _number(i.currentStock),
                i.status,
              ]).toList(),
            ),

            pw.SizedBox(height: 18),
            pw.Text(
              'Stock Level by Category',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.TableHelper.fromTextArray(
              headers: ['Category', 'Inventory item count'],
              data: categoryData.map((item) {
                final category =
                    item['category']?.toString() ?? 'Others';
                final count =
                    (item['count'] as num?)?.toInt() ?? 0;
                return [category, '$count'];
              }).toList(),
            ),

            pw.SizedBox(height: 12),
            pw.Text(
              'Production data: $lineItems line items.',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (_) async => doc.save(),
        name:
            'BENZ_Coffee_Report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _card(
    Widget child, {
    EdgeInsets padding = const EdgeInsets.all(20),
  }) =>
      Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: BenzColors.cardShadow,
              blurRadius: 12,
            ),
          ],
        ),
        child: child,
      );

  /// Summary card in the Dashboard format: everything centered.
  Widget _metric(
    String title,
    String value,
    IconData icon,
    String detail,
  ) =>
      _card(
        SizedBox(
          height: 128,
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: BenzColors.surfaceCream,
                child: Icon(
                  icon,
                  size: 19,
                  color: BenzColors.primaryBrown,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: BenzColors.darkEspresso,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 34,
                  height: 1.1,
                  fontWeight: FontWeight.bold,
                  color: BenzColors.darkEspresso,
                ),
              ),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.2,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
      );

  void _showUsageDialog(List<_ReportUsageItem> ingredients) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 24,
        ),
        child: SizedBox(
          width: 680,
          height: 640,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 18, 28, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ingredients Usage',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: BenzColors.darkEspresso,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(
                        Icons.close,
                        size: 28,
                        color: BenzColors.darkEspresso,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Usage estimated from production records (${_kRanges[_days]!.toLowerCase()})',
                  style: const TextStyle(
                    fontSize: 15,
                    color: BenzColors.dateColor,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: _UsageTable(
                    ingredients: ingredients,
                    large: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(
        animation: MockDataHub.instance,
        builder: (context, _) {
          final hub = MockDataHub.instance;

          final report = hub.getReports();

          final summary =
              report['summary'] as Map<String, dynamic>? ?? {};

          final usageData =
              report['ingredient_usage'] as Map<String, dynamic>? ?? {};

          final usageItems =
              (usageData['items'] as List<dynamic>? ?? [])
                  .map(
                    (item) => _ReportUsageItem.fromJson(
                      item as Map<String, dynamic>,
                    ),
                  )
                  .toList();

          final total =
              (summary['total_production'] as num?)?.toInt() ?? 0;

          final low =
              (summary['low_stock_items'] as num?)?.toInt() ?? 0;

          final usedCount =
              (summary['ingredients_used'] as num?)?.toInt() ?? 0;

          // Production chart data from Django.
          final production =
              report['production_over_time'] as Map<String, dynamic>? ?? {};

          final productionData =
              production['data'] as List<dynamic>? ?? [];

          final values = productionData
              .map(
                (item) =>
                    (item['units'] as num?)?.toInt() ?? 0,
              )
              .toList();

          final bucketCount = values.length;

          String bucketLabel(int i) {
            final date = DateTime.tryParse(
              productionData[i]['date']?.toString() ?? '',
            );

            if (date == null) return '';

            return _days <= 30
                ? DateFormat('d').format(date)
                : DateFormat('MMM d').format(date);
          }

          // Inventory status from Django.
          final inventoryStatus =
              report['inventory_status'] as Map<String, dynamic>? ?? {};

          final statusCounts = [
            (inventoryStatus['in_stock'] as num?)?.toInt() ?? 0,
            (inventoryStatus['low_stock'] as num?)?.toInt() ?? 0,
            (inventoryStatus['out_of_stock'] as num?)?.toInt() ?? 0,
          ];

          // Category data from Django.
          final categoryData =
              report['stock_by_category'] as List<dynamic>? ?? [];

          final categoryCounts = {
            for (final item in categoryData)
              item['category'].toString():
                  (item['count'] as num?)?.toInt() ?? 0,
          };

          final inventoryTotal =
              (inventoryStatus['total'] as num?)?.toInt() ?? 0;

          final titleRow = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('REPORTS', style: BenzText.pageTitle),
                    SizedBox(height: 4),
                    Text(
                      'Production and inventory insights',
                      style: BenzText.pageSubtitle,
                    ),
                  ],
                ),
              ),
              DropdownButton<int>(
                value: _days,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: BenzColors.darkEspresso,
                ),
                items: _kRanges.entries
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _days = v);
                    MockDataHub.instance.loadReports(days: v);
                  }
                },
              ),
            ],
          );

          final metrics = LayoutBuilder(
            builder: (context, c) {
              final cards = [
                _metric(
                  'Total Production',
                  '$total',
                  Icons.local_cafe_outlined,
                  'units produced',
                ),
                _metric(
                  'Ingredients Used',
                  '$usedCount',
                  Icons.soup_kitchen_outlined,
                  'distinct ingredients',
                ),
                _metric(
                  'Low Stock Items',
                  '$low',
                  Icons.warning_amber_rounded,
                  'low or out of stock',
                ),
              ];

              if (c.maxWidth < 640) {
                return Column(
                  children: [
                    for (final w in cards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: w,
                      ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 16),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 16),
                  Expanded(child: cards[2]),
                ],
              );
            },
          );

          final chart = _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 320,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _ProductionBars(values),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: List.generate(
                    bucketCount,
                    (i) => Expanded(
                      child: Text(
                        bucketLabel(i),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          fontSize: _days <= 7
                              ? 10
                              : (_days <= 30 ? 8 : 9),
                          color: BenzColors.dateColor,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                Text(
                  'Total Produced Units: $total',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          );

          // Both columns below have exactly the same total height
          // so the cards line up.
          const usageCardHeight = 472.0;
          const statusCardHeight = 190.0;
          const categoryCardHeight = 192.0;

          final usageSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Ingredients Usage',
                'Usage estimated from production records',
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: usageCardHeight,
                child: _card(
                  _UsageTable(
                    ingredients: usageItems,
                    scrollLock: _lockPage,
                    onExpand: () => _showUsageDialog(usageItems),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                ),
              ),
            ],
          );

          final statusSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Inventory Status',
                'Inventory Items per Category',
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: statusCardHeight,
                child: _card(
                  Row(
                    children: [
                      SizedBox(
                        width: 150,
                        height: 150,
                        child: CustomPaint(
                          painter: _Donut(statusCounts),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _legend(
                              'In Stock',
                              statusCounts[0],
                              _kInStock,
                            ),
                            _legend(
                              'Low Stock',
                              statusCounts[1],
                              _kLowStock,
                            ),
                            _legend(
                              'Out of Stock',
                              statusCounts[2],
                              _kOutStock,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _sectionHeader(
                'Stock Level by Category',
                'Ingredients per category',
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: categoryCardHeight,
                child: _card(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: categoryCounts.entries.map((e) {
                      return Row(
                        children: [
                          SizedBox(
                            width: 145,
                            child: Text(
                              e.key,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: LinearProgressIndicator(
                                value: inventoryTotal == 0
                                    ? 0
                                    : e.value / inventoryTotal,
                                minHeight: 14,
                                backgroundColor: BenzColors.surfaceCream,
                                color: _kCategoryColors[e.key] ??
                                    BenzColors.primaryBrown,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('${e.value}'),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          );

          return ValueListenableBuilder<bool>(
            valueListenable: _lockPage,
            builder: (context, locked, page) =>
                SingleChildScrollView(
              physics: locked
                  ? const NeverScrollableScrollPhysics()
                  : null,
              child: page,
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleRow,
                  const SizedBox(height: 20),
                  metrics,
                  const SizedBox(height: 25),
                  _sectionHeader(
                    'Production Over Time',
                    '${DateFormat('MMMM d, yyyy').format(_start)} – ${DateFormat('MMMM d, yyyy').format(DateTime.now())}',
                  ),
                  const SizedBox(height: 8),
                  chart,
                  const SizedBox(height: 25),
                  LayoutBuilder(
                    builder: (context, c) {
                      if (c.maxWidth < 900) {
                        return Column(
                          children: [
                            usageSection,
                            const SizedBox(height: 24),
                            statusSection,
                          ],
                        );
                      }

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: usageSection),
                          const SizedBox(width: 20),
                          Expanded(child: statusSection),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed:
                          _exporting ? null : () => _export(hub),
                      icon: Icon(
                        _exporting
                            ? Icons.hourglass_top
                            : Icons.picture_as_pdf_outlined,
                      ),
                      label: Text(
                        _exporting
                            ? 'Preparing PDF...'
                            : 'Export Report (PDF)',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BenzColors.primaryBrown,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _legend(String label, int count, Color color) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            CircleAvatar(radius: 7, backgroundColor: color),
            const SizedBox(width: 9),
            Expanded(child: Text(label)),
            Text('$count'),
          ],
        ),
      );
}


class _ReportUsageItem {
  final String id;
  final String name;
  final double used;
  final String unit;
  final String status;
  final double currentStock;
  final String category;

  const _ReportUsageItem({
    required this.id,
    required this.name,
    required this.category,
    required this.used,
    required this.unit,
    required this.status,
    required this.currentStock,
  });

  factory _ReportUsageItem.fromJson(Map<String, dynamic> json) {
    return _ReportUsageItem(
      id: json['ingredient_id'].toString(),
      name: json['name'] ?? '',
      category: (json['category'] ?? json['type'] ?? '').toString(),
      used: (json['used'] as num?)?.toDouble() ?? 0,
      unit: json['unit'] ?? '',
      status: json['status_label'] ?? 'Normal',
      currentStock:
          (json['current_stock'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Ingredient usage list with a status filter and a visible scroll thumb.
/// Used inline on the Reports screen and inside the "View all" pop-up.
class _UsageTable extends StatefulWidget {
  final List<_ReportUsageItem> ingredients;
  final bool large;
  final ValueNotifier<bool>? scrollLock;
  final VoidCallback? onExpand;

  const _UsageTable({
    required this.ingredients,
    this.large = false,
    this.onExpand,
    this.scrollLock,
  });

  @override
  State<_UsageTable> createState() => _UsageTableState();
}

class _UsageTableState extends State<_UsageTable> {
  final ScrollController _controller = ScrollController();
  String _filter = 'All';
  static const double _endSlot = 36;
  double? _wheelTarget;
  bool _hover = false;

  static const _filters = [
    'All',
    'Normal',
    'Low',
    'Out/Empty',
  ];

  Widget _statusFilter(TextStyle head) =>
      DropdownButton<String>(
        value: _filter,
        isDense: true,
        isExpanded: true,
        icon: const SizedBox.shrink(),
        items: _filters
            .map(
              (f) => DropdownMenuItem(
                value: f,
                alignment: Alignment.center,
                child: Text(f),
              ),
            )
            .toList(),
        selectedItemBuilder: (context) => _filters
            .map(
              (f) => SizedBox(
                width: double.infinity,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        f == 'All' ? 'Status' : f,
                        style: head,
                      ),
                      const Icon(
                        Icons.arrow_drop_down,
                        color: Colors.black54,
                      ),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
        onChanged: (v) => setState(() => _filter = v!),
      );

  @override
  void dispose() {
    final lock = widget.scrollLock;

    if (lock != null && lock.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          lock.value = false;
        } catch (_) {}
      });
    }

    _controller.dispose();
    super.dispose();
  }

  bool _matches(_ReportUsageItem i) {
    switch (_filter) {
      case 'Normal':
        return i.status == 'Normal';
      case 'Low':
        return i.status == 'Low';
      case 'Out/Empty':
        return i.status.toLowerCase().contains('out');
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.ingredients.where(_matches).toList();
    final fs = widget.large ? 16.0 : 14.0;

    const head = TextStyle(
      fontWeight: FontWeight.bold,
      color: BenzColors.darkEspresso,
    );

    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              flex: 4,
              child: Text('Items', style: head),
            ),
            const Expanded(
              flex: 2,
              child: Text('Used', style: head),
            ),
            Expanded(
              flex: 2,
              child: _statusFilter(head),
            ),
            const SizedBox(width: _endSlot),
          ],
        ),
        const Divider(
          height: 8,
          color: BenzColors.primaryBrown,
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(
                  child: Text(
                    'No ingredients match this filter.',
                    style: TextStyle(
                      color: BenzColors.dateColor,
                    ),
                  ),
                )
              : MouseRegion(
                  onEnter: (_) {
                    setState(() => _hover = true);
                    widget.scrollLock?.value = true;
                  },
                  onExit: (_) {
                    setState(() => _hover = false);
                    widget.scrollLock?.value = false;
                  },
                  child: Listener(
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        GestureBinding.instance.pointerSignalResolver
                            .register(event, (e) {
                          if (!_controller.hasClients) return;

                          final pos = _controller.position;
                          final dy =
                              (e as PointerScrollEvent).scrollDelta.dy *
                                  0.6;

                          _wheelTarget = ((_wheelTarget ?? pos.pixels) + dy)
                              .clamp(
                                pos.minScrollExtent,
                                pos.maxScrollExtent,
                              );

                          _controller.animateTo(
                            _wheelTarget!,
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeOut,
                          ).whenComplete(() => _wheelTarget = null);
                        });
                      }
                    },
                    child: _FixedThumbScrollbar(
                      controller: _controller,
                      visible: _hover,
                      thumbLength: widget.large ? 90 : 70,
                      child: ListView.builder(
                        controller: _controller,
                        primary: false,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: ClampingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 8),
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final i = list[index];

                          return Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: widget.large ? 8 : 6,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        i.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: fs),
                                      ),
                                      if (i.category.isNotEmpty)
                                        Text(
                                          i.category,
                                          style: TextStyle(
                                            fontSize: fs - 2,
                                            color: BenzColors.dateColor,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    '${_fmtNum(i.used)} ${i.unit}',
                                    style: TextStyle(fontSize: fs),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Center(
                                    child: Text(
                                      i.status,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: fs,
                                        fontWeight: FontWeight.w600,
                                        color: i.status == 'Low'
                                            ? const Color(0xFFC77700)
                                            : i.status
                                                    .toLowerCase()
                                                    .contains('out')
                                                ? BenzColors.dangerText
                                                : BenzColors.inStockText,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: _endSlot),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 10),
        Text(
          _filter == 'All'
              ? '${list.length} items'
              : '${list.length} of ${widget.ingredients.length} items',
          style: TextStyle(
            fontSize: fs - 1,
            color: BenzColors.darkEspresso,
          ),
        ),
      ],
    );

    if (widget.onExpand == null) return table;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        table,
        Positioned(
          top: -12,
          right: -4,
          child: _ExpandChevronsButton(
            tooltip: 'Expand Ingredients Usage',
            onTap: widget.onExpand!,
          ),
        ),
      ],
    );
  }
}

/// Scrollbar with a fixed-length thumb.
class _FixedThumbScrollbar extends StatelessWidget {
  final ScrollController controller;
  final Widget child;
  final bool visible;
  final double thumbLength;

  const _FixedThumbScrollbar({
    required this.controller,
    required this.child,
    required this.visible,
    this.thumbLength = 70,
  });

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          child,
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: 14,
            child: LayoutBuilder(
              builder: (context, c) => AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  if (!controller.hasClients ||
                      !controller.position.hasContentDimensions) {
                    return const SizedBox.shrink();
                  }

                  final max = controller.position.maxScrollExtent;
                  if (max <= 0) return const SizedBox.shrink();

                  final thumb = math
                      .max(thumbLength, c.maxHeight - 2 * max)
                      .clamp(24.0, c.maxHeight);

                  final travel = c.maxHeight - thumb;
                  final top = travel *
                      (controller.offset / max).clamp(0.0, 1.0);

                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragUpdate: (d) {
                      if (travel <= 0) return;

                      controller.jumpTo(
                        (controller.offset +
                                d.delta.dy / travel * max)
                            .clamp(0.0, max),
                      );
                    },
                    child: Stack(
                      children: [
                        Positioned(
                          top: top,
                          right: 2,
                          width: 8,
                          height: thumb,
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: visible ? 1 : 0,
                              duration: const Duration(milliseconds: 150),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: BenzColors.primaryBrown
                                      .withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      );
}

/// Expand button copied from the Dashboard's Stock Alerts card.
class _ExpandChevronsButton extends StatelessWidget {
  final VoidCallback onTap;
  final String tooltip;

  const _ExpandChevronsButton({
    required this.onTap,
    required this.tooltip,
  });

  static const double _slot = 9;
  static const double _glyph = 20;

  Widget _chevron(IconData icon) => SizedBox(
        width: _glyph,
        height: _slot,
        child: OverflowBox(
          maxWidth: _glyph,
          maxHeight: _glyph,
          child: Icon(
            icon,
            size: _glyph,
            color: BenzColors.primaryBrown,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Transform.rotate(
                angle: 0.785,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _chevron(Icons.keyboard_arrow_up),
                    _chevron(Icons.keyboard_arrow_down),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _ProductionBars extends CustomPainter {
  final List<int> values;

  _ProductionBars(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = math.max(1, values.fold<int>(0, math.max));

    final grid = Paint()
      ..color = const Color(0xFFE9DFDA)
      ..strokeWidth = 1;

    for (var j = 0; j < 5; j++) {
      final y = 20 + (size.height - 40) * j / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (values.isEmpty) return;

    final slot = size.width / values.length;
    final barWidth = math.max(2.0, math.min(22.0, slot * 0.65));

    final paint = Paint()..color = BenzColors.chartBrown;

    for (var i = 0; i < values.length; i++) {
      final h = (size.height - 42) * values[i] / maxValue;

      canvas.drawRect(
        Rect.fromLTWH(
          i * slot + (slot - barWidth) / 2,
          size.height - 22 - h,
          barWidth,
          h,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProductionBars old) =>
      old.values.toString() != values.toString();
}

class _Donut extends CustomPainter {
  final List<int> values;

  _Donut(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (a, b) => a + b);
    final colors = [_kInStock, _kLowStock, _kOutStock];

    final rect = Rect.fromLTWH(
      10,
      10,
      size.width - 20,
      size.height - 20,
    );

    var start = -math.pi / 2;

    for (var i = 0; i < values.length; i++) {
      final sweep =
          total == 0 ? 0.0 : 2 * math.pi * values[i] / total;

      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 20,
      );

      start += sweep;
    }

    final text = TextPainter(
      text: TextSpan(
        text: '$total',
        style: const TextStyle(
          color: BenzColors.darkEspresso,
          fontSize: 25,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();

    text.paint(
      canvas,
      Offset(
        (size.width - text.width) / 2,
        (size.height - text.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _Donut old) =>
      old.values.toString() != values.toString();
}
