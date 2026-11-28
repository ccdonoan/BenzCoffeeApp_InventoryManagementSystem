import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mock_repository.dart';

/// Shared title style so every card title looks the same.
/// TIP: move this into app_theme.dart (e.g. BenzText.cardTitle) and reuse it on ALL pages.
const TextStyle kCardTitleStyle = TextStyle(
  fontSize: 22,
  fontWeight: FontWeight.w800,
  color: BenzColors.darkEspresso,
);

/// Subtle brown (BenzColors.primaryBrown #704232 at 50% opacity) for scroll hints.
const Color _kScrollHintColor = Color(0x80704232);

class DashboardScreen extends StatelessWidget {
  /// Called when the user taps "View Inventory" in the Stock Overview card.
  /// The shell should switch to the Inventory tab so the sidebar stays visible
  /// (same wiring as ProductionScreen.onViewInventory).
  final VoidCallback? onViewInventory;

  const DashboardScreen({super.key, this.onViewInventory});

  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const double _gridHeight = 256; // 2 cards (120) + gap (16)
  static const double _chartCardHeight = 340;

  BoxDecoration get _cardDecoration => BoxDecoration(
        color: BenzColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: BenzColors.cardShadow, blurRadius: 12)],
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: MockDataHub.instance,
      builder: (context, _) {
        final hub = MockDataHub.instance;

        // Show loading state while the Dashboard API is being requested.
        if (hub.dashboardLoading) {
          return const Center(
            child: CircularProgressIndicator(
              color: BenzColors.primaryBrown,
            ),
          );
        }

        // Show an error instead of displaying fallback or outdated metrics.
        if (hub.dashboardError != null) {
          return _buildDashboardError(context, hub.dashboardError!);
        }

        // Do not display local fallback values if API data has not loaded.
        if (hub.dashboardData == null) {
          return _buildDashboardError(
            context,
            'Dashboard data is not available. Please try again.',
          );
        }

        final ingredients = hub.getIngredients();
        final now = DateTime.now();
        final todayLabel = '${_days[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';

        // Values retrieved from the Dashboard API.
        final summary =
            hub.dashboardData?['summary'] as Map<String, dynamic>?;

        final todaysProduction =
            (summary?['production_today'] as num?)?.toInt() ?? 0;

        final lowCount =
            (summary?['low_stock_alerts'] as num?)?.toInt() ?? 0;

        final outCount =
            (summary?['out_of_stock_alerts'] as num?)?.toInt() ?? 0;

        final totalCount =
            (summary?['total_ingredients'] as num?)?.toInt() ?? 0;

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---- Title header (bigger) ----
              const Text(
                'Good morning, Benz Coffee',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: BenzColors.darkEspresso,
                ),
              ),
              const SizedBox(height: 6),
              Text(todayLabel, style: const TextStyle(fontSize: 16, color: BenzColors.darkEspresso)),
              const SizedBox(height: 28),

              // ---- Metric grid (left) + Stock alerts (right) ----
              LayoutBuilder(builder: (context, c) {
                final wide = c.maxWidth >= 900;
                final grid = _metricGrid(
                  total: totalCount,
                  low: lowCount,
                  out: outCount,
                  production: todaysProduction,
                );
                final alerts = _stockAlerts(context, ingredients);

                if (wide) {
                  return SizedBox(
                    height: _gridHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: grid),
                        const SizedBox(width: 20),
                        Expanded(child: alerts),
                      ],
                    ),
                  );
                }
                return Column(
                  children: [
                    grid,
                    const SizedBox(height: 20),
                    SizedBox(height: _gridHeight, child: alerts),
                  ],
                );
              }),
              const SizedBox(height: 24),

              // ---- Charts ----
              LayoutBuilder(builder: (context, c) {
                final wide = c.maxWidth >= 900;
                final bar = SizedBox(height: _chartCardHeight, child: _StockLevelCard(ingredients: ingredients));
                final overview = SizedBox(height: _chartCardHeight, child: _buildOverview(context, ingredients));
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: bar),
                      const SizedBox(width: 20),
                      Expanded(child: overview),
                    ],
                  );
                }
                return Column(children: [bar, const SizedBox(height: 20), overview]);
              }),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDashboardError(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 56,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 16),
            const Text(
              'Unable to Load Dashboard',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: BenzColors.darkEspresso,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'We could not retrieve the latest dashboard information. '
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black45,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                MockDataHub.instance.loadDashboard();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: BenzColors.darkEspresso,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  // ---------------------------------------------------------------------------
  // Metric cards: 2x2 "four-leaf clover" grid
  // ---------------------------------------------------------------------------
  Widget _metricGrid({
    required int total,
    required int low,
    required int out,
    required int production,
  }) {
    return Column(
      children: [
        Row(children: [
          Expanded(child: _metricCard('Total Ingredients', '$total', 'ingredients')),
          const SizedBox(width: 16),
          Expanded(child: _metricCard('Low Stocks', '$low', 'alerts')),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _metricCard('Out of Stock', '$out', 'critical status')),
          const SizedBox(width: 16),
          Expanded(child: _metricCard("Today's Production", '$production', 'units')),
        ]),
      ],
    );
  }

  Widget _metricCard(String title, String val, String sub) {
    return Container(
      height: 120,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: _cardDecoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w600, color: BenzColors.darkEspresso),
          ),
          const SizedBox(height: 2),
          Text(
            val,
            style: const TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso),
          ),
          Text(sub, style: const TextStyle(fontSize: 13, height: 1.2, color: Colors.black54)),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Stock alerts: color-coded dot + "Reorder" label
  // ---------------------------------------------------------------------------
  Widget _stockAlerts(BuildContext context, List<Ingredient> ingredients) {
    final alerts = ingredients.where((i) => i.status != StockStatus.inStock).toList();

    // The card itself is NOT tappable; only the expand icon in the header is.
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined, color: Color(0xFFBD6941)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Stock Alerts (${alerts.length})',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso),
              ),
            ),
            _ExpandChevronsButton(onTap: () => _showStockAlertsDialog(context, alerts)),
          ]),
          const SizedBox(height: 10),
          Expanded(child: _StockAlertsList(alerts: alerts)),
        ],
      ),
    );
  }

  // Larger pop-up version of the Stock Alerts list (same dialog style as Product History).
  void _showStockAlertsDialog(BuildContext context, List<Ingredient> alerts) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: SizedBox(
            width: 580,
            height: 616,
            child: Padding(
              // Same 22px padding on both sides as the Stock Overview card.
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header, subtitle and divider share the same 22px side padding as the list.
                  Padding(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                              'Stock Alerts (${alerts.length})',
                              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(Icons.close, size: 28, color: BenzColors.darkEspresso),
                          ),
                        ]),
                        const Padding(
                          padding: EdgeInsets.only(left: 2),
                          child: Text(
                            'Ingredients that are low or out of stock',
                            style: TextStyle(fontSize: 17, color: BenzColors.darkEspresso),
                          ),
                        ),
                        // Same divider as the "Edit order details" dialog in Production.
                        const Divider(height: 28, color: Color(0xFFE8DDD8)),
                      ],
                    ),
                  ),
                  Expanded(child: _StockAlertsList(alerts: alerts, large: true)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Stock overview with "View Inventory" button
  // ---------------------------------------------------------------------------
  Widget _buildOverview(BuildContext context, List<Ingredient> items) {
    final good = items.where((i) => i.status == StockStatus.inStock).length;
    final low = items.where((i) => i.status == StockStatus.lowStock).length;
    final out = items.where((i) => i.status == StockStatus.outOfStock).length;

    return Container(
      // Smaller bottom padding so the card isn't top-heavy.
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Stock Overview', textAlign: TextAlign.center, style: kCardTitleStyle),
          const Spacer(flex: 2),
          _overviewRow('In Stock', good, items.length, const Color(0xFF2AA779)),
          const SizedBox(height: 18),
          _overviewRow('Low Stock', low, items.length, const Color(0xFFF2A83B)),
          const SizedBox(height: 18),
          _overviewRow('Out of Stock', out, items.length, const Color(0xFFE0524B)),
          // Fixed, small gap keeps the button close to the progress bars.
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              // Switches the shell to the Inventory tab (sidebar stays visible).
              onPressed: onViewInventory,
              icon: const Icon(Icons.inventory_2_outlined, size: 18),
              label: const Text('View Inventory'),
              style: ElevatedButton.styleFrom(
                backgroundColor: BenzColors.darkEspresso,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const Spacer(flex: 1),
        ],
      ),
    );
  }

  Widget _overviewRow(String label, int count, int total, Color color) => Row(children: [
        SizedBox(width: 92, child: Text(label)),
        Expanded(
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : count / total,
            minHeight: 13,
            color: color,
            backgroundColor: const Color(0xFFF1E9E4),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(width: 12),
        Text('$count', style: const TextStyle(fontWeight: FontWeight.bold)),
      ]);
}

// -----------------------------------------------------------------------------
// Stock Level card: bigger, with an always-visible scrollbar + scroll hint
// -----------------------------------------------------------------------------
class _StockLevelCard extends StatefulWidget {
  final List<Ingredient> ingredients;
  const _StockLevelCard({required this.ingredients});

  @override
  State<_StockLevelCard> createState() => _StockLevelCardState();
}

class _StockLevelCardState extends State<_StockLevelCard> {
  final ScrollController _controller = ScrollController();
  static const double _itemWidth = 90;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = widget.ingredients;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: BenzColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: BenzColors.cardShadow, blurRadius: 12)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Stock Level', textAlign: TextAlign.center, style: kCardTitleStyle),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              if (ingredients.isEmpty) return const Center(child: Text('No ingredients yet'));

              final maximum = ingredients.map((i) => i.currentStock).reduce((a, b) => a > b ? a : b);
              final contentWidth = math.max(constraints.maxWidth, ingredients.length * _itemWidth);
              final overflows = contentWidth > constraints.maxWidth;

              const scrollbarGap = 16.0;
              const hintHeight = 36.0;
              final available = constraints.maxHeight - scrollbarGap - (overflows ? hintHeight : 0);
              // space reserved for value text (~20) and name label (~40)
              final maxBar = (available - 64).clamp(40.0, 220.0).toDouble();

              return Column(
                children: [
                  SizedBox(
                    height: available + scrollbarGap,
                    child: Stack(
                      children: [
                      SingleChildScrollView(
                        controller: _controller,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(bottom: scrollbarGap),
                        child: SizedBox(
                          width: contentWidth,
                          height: available,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: overflows ? MainAxisAlignment.start : MainAxisAlignment.spaceEvenly,
                            children: ingredients.map((item) {
                              final color = item.status == StockStatus.outOfStock
                                  ? const Color(0xFFE0524B)
                                  : item.status == StockStatus.lowStock
                                      ? const Color(0xFFF2A83B)
                                      : const Color(0xFF2AA779);
                              final barHeight =
                                  (maximum <= 0 ? 4.0 : item.currentStock / maximum * maxBar).clamp(4.0, maxBar).toDouble();
                              return SizedBox(
                                width: _itemWidth,
                                child: Tooltip(
                                  message: '${item.name}: ${item.currentStock} ${item.unit}',
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        item.currentStock.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), ''),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        width: 44,
                                        height: barHeight,
                                        decoration: BoxDecoration(
                                          color: color,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      SizedBox(
                                        height: 32,
                                        child: Center(
                                          child: Text(
                                            item.name,
                                            maxLines: 2,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      if (overflows)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 10,
                          child: _ShortScrollThumb(controller: _controller, axis: Axis.horizontal, fraction: 0.3),
                        ),
                      ],
                    ),
                  ),
                  if (overflows)
                    const SizedBox(
                      height: hintHeight,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Scroll to see more', style: TextStyle(fontSize: 12, color: _kScrollHintColor)),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 14, color: _kScrollHintColor),
                        ],
                      ),
                    ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Stock Alerts list: always-visible scrollbar + "Scroll to see more" hint.
// Used by both the dashboard card and the expanded pop-up.
// -----------------------------------------------------------------------------
class _StockAlertsList extends StatefulWidget {
  final List<Ingredient> alerts;
  final bool large;
  const _StockAlertsList({required this.alerts, this.large = false});

  @override
  State<_StockAlertsList> createState() => _StockAlertsListState();
}

class _StockAlertsListState extends State<_StockAlertsList> {
  final ScrollController _controller = ScrollController();
  bool _overflows = false;
  static const double _gutter = 14; // right space reserved for the thumb, only while the list overflows

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _checkOverflow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final overflows = _controller.position.maxScrollExtent > 0;
      if (overflows != _overflows) setState(() => _overflows = overflows);
    });
  }

  @override
  Widget build(BuildContext context) {
    _checkOverflow();
    final alerts = widget.alerts;
    final large = widget.large;

    if (alerts.isEmpty) {
      return const Center(child: Text('All ingredients are in stock.'));
    }

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView.separated(
                controller: _controller,
                padding: EdgeInsets.zero,
                itemCount: alerts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final i = alerts[index];
                  final isOut = i.status == StockStatus.outOfStock;
                  final color = isOut ? const Color(0xFFD14E43) : const Color(0xFFDC922E);
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: large ? 8 : 4),
                    child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Left side: dot + name, takes all remaining width.
                      Expanded(
                        child: Row(children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              i.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: large ? 16 : 14),
                            ),
                          ),
                        ]),
                      ),
                      // Right side: quantity + Reorder tag, flush with the right padding.
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                          width: large ? 90 : null,
                          child: Text(
                            '${i.currentStock} ${i.unit}',
                            textAlign: TextAlign.right,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: large ? 16 : 14),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: large ? 12 : 10, vertical: large ? 4 : 3),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Reorder',
                            style: TextStyle(fontSize: large ? 13 : 12, fontWeight: FontWeight.w600, color: color),
                          ),
                        ),
                      ]),
                    ]),
                  );
                },
              ),
              ),
              // Gutter for the scrollbar thumb. Zero when nothing scrolls, so rows end exactly at the card padding.
              SizedBox(
                width: _overflows ? _gutter : 0,
                child: _overflows
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _ShortScrollThumb(controller: _controller),
                      )
                    : null,
              ),
            ],
          ),
        ),
        if (_overflows)
          const Padding(
            // Extra gap so the hint isn't crammed against the scrollbar.
            padding: EdgeInsets.only(top: 22, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('Scroll to see more', style: TextStyle(fontSize: 12, color: _kScrollHintColor)),
                SizedBox(width: 4),
                Icon(Icons.arrow_downward_rounded, size: 14, color: _kScrollHintColor),
              ],
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Short, subtle brown scroll thumb (replaces Flutter's Scrollbar, which cannot
// cap the thumb length). Used by Stock Alerts (vertical) and Stock Level (horizontal).
// -----------------------------------------------------------------------------
class _ShortScrollThumb extends StatelessWidget {
  final ScrollController controller;
  final Axis axis;
  final double fraction; // thumb length as a share of the track
  final double thickness;

  const _ShortScrollThumb({
    required this.controller,
    this.axis = Axis.vertical,
    this.fraction = 0.35,
  }) : thickness = 6;

  @override
  Widget build(BuildContext context) {
    final vertical = axis == Axis.vertical;

    return LayoutBuilder(builder: (context, constraints) {
      final track = vertical ? constraints.maxHeight : constraints.maxWidth;
      final thumbLength = math.min(math.max(track * fraction, 24.0), track);
      final travel = track - thumbLength;

      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final ready = controller.hasClients && controller.position.hasContentDimensions;
          final maxExtent = ready ? controller.position.maxScrollExtent : 0.0;
          final position = maxExtent <= 0 ? 0.0 : (controller.offset / maxExtent).clamp(0.0, 1.0);

          void drag(double delta) {
            if (maxExtent <= 0 || travel <= 0) return;
            final next = controller.offset + delta * maxExtent / travel;
            controller.jumpTo(next.clamp(0.0, maxExtent).toDouble());
          }

          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: vertical ? (d) => drag(d.delta.dy) : null,
              onHorizontalDragUpdate: vertical ? null : (d) => drag(d.delta.dx),
              child: Stack(
                children: [
                  // Faint track
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        width: vertical ? 2 : null,
                        height: vertical ? null : 2,
                        decoration: BoxDecoration(
                          color: BenzColors.primaryBrown.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  // Short thumb: BenzColors.primaryBrown (#704232) at 40% opacity
                  Positioned(
                    top: vertical ? position * travel : 0,
                    bottom: vertical ? null : 0,
                    left: vertical ? 0 : position * travel,
                    right: vertical ? 0 : null,
                    width: vertical ? null : thumbLength,
                    height: vertical ? thumbLength : null,
                    child: Center(
                      child: Container(
                        width: vertical ? thickness : null,
                        height: vertical ? null : thickness,
                        decoration: BoxDecoration(
                          color: BenzColors.primaryBrown.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(thickness),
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
    });
  }
}

// -----------------------------------------------------------------------------
// Expand button: an up chevron (^) above a down chevron (v) with a small gap,
// drawn as two simple line icons. Only this button opens the Stock Alerts pop-up.
// -----------------------------------------------------------------------------
class _ExpandChevronsButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ExpandChevronsButton({required this.onTap});

  // Each chevron gets a short slot; the 20px glyph is centered in it and may
  // overflow the slot. Slot height = gap between the chevron tips + glyph overlap,
  // so 9px leaves about a 3px gap and the points never touch.
  static const double _slot = 9;
  static const double _glyph = 20;

  // Fixed width is required: inside a Row, an OverflowBox with no width limit
  // would receive unbounded width and overflow by "Infinity" pixels.
  Widget _chevron(IconData icon) => SizedBox(
        width: _glyph,
        height: _slot,
        child: OverflowBox(
          maxWidth: _glyph,
          maxHeight: _glyph,
          child: Icon(icon, size: _glyph, color: BenzColors.primaryBrown),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Transparent Material so the ripple shows on top of the card background.
    return Material(
      type: MaterialType.transparency,
      child: Tooltip(
        message: 'Expand Stock Alerts',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
  padding: const EdgeInsets.all(8),
  child: Transform.rotate(
    angle: 0.785, // about 45 degrees (pi / 4), clockwise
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
}