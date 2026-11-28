import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mock_repository.dart';

class ProductionScreen extends StatefulWidget {
  const ProductionScreen({
    super.key,
    this.onViewInventory,
    this.onViewHistory,
  });

  final VoidCallback? onViewInventory;
  final VoidCallback? onViewHistory;

  @override
  State<ProductionScreen> createState() => _ProductionScreenState();
}

// CUSTOMIZATION OPTIONS FOR ONE ORDER ITEM
// (kept locally so the OrderCartItem model does not need to change yet)
class _ItemCustomization {
  String? temperature; // 'Hot' / 'Cold' (drinks only)
  String? ice; // 'No Ice' / 'Less Ice' / 'Regular Ice' / 'Extra Ice'
  String? sugar; // '0%' / '25%' / '50%' / '75%' / '100%'
  bool noStraw;
  Set<String> addOns;
  String notes;

  _ItemCustomization({
    this.temperature,
    this.ice,
    this.sugar,
    this.noStraw = false,
    Set<String>? addOns,
    this.notes = '',
  }) : addOns = addOns ?? <String>{};

  _ItemCustomization copy() => _ItemCustomization(
        temperature: temperature,
        ice: ice,
        sugar: sugar,
        noStraw: noStraw,
        addOns: {...addOns},
        notes: notes,
      );

  // SHORT TEXT SHOWN UNDER THE ITEM NAME IN ORDER SUMMARY
  String get summary {
    final parts = <String>[
      if (temperature != null) temperature!,
      if (temperature == 'Cold' && ice != null) ice!,
      if (sugar != null) '$sugar sugar',
      if (noStraw) 'No straw',
      ...addOns,
      if (notes.trim().isNotEmpty) 'Note: ${notes.trim()}',
    ];
    return parts.join(' • ');
  }
}

class _ProductionScreenState extends State<ProductionScreen> {
  String _selectedMainCategory = 'All';
  String _selectedSubcategory = 'All';

  // SEARCH
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  String? _confirmedOrderId;
  int _lastOrderedCount = 0;
  int _lastProductTypes = 0;
  DateTime? _confirmedAt;

  final List<OrderCartItem> _orderSummary = [];

  // CUSTOMIZATIONS PER ORDER ITEM (identity based)
  final Map<OrderCartItem, _ItemCustomization> _customizations =
      Map.identity();

  // DRINK SUBCATEGORIES
  final List<String> _drinkSubcategories = [
    'Hot Coffee',
    'Iced Coffee',
    'Frappe',
    'Milk Tea',
    'Iced Tea',
  ];

  // TEMPORARY ADD-ON PLACEHOLDERS (price / source not defined yet)
  final List<String> _addOnPlaceholders = [
    'Add-on 1',
    'Add-on 2',
    'Add-on 3',
  ];

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    MockDataHub.instance.loadProductionHistory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // CHECK IF A RECIPE BELONGS TO THE DRINK CATEGORY
  bool _isDrink(Recipe recipe) {
    return _drinkSubcategories.any(
      (category) =>
          category.toLowerCase() == recipe.subcategory.toLowerCase(),
    );
  }

  // GET AVAILABLE SUBCATEGORIES BASED ON SELECTED MAIN CATEGORY
  List<String> _getSubcategories(List<Recipe> recipes) {
    if (_selectedMainCategory == 'Drink') {
      return [
        'All',
        ..._drinkSubcategories.where(
          (category) => recipes.any(
            (recipe) =>
                recipe.subcategory.toLowerCase() ==
                category.toLowerCase(),
          ),
        ),
      ];
    }

    if (_selectedMainCategory == 'Food') {
      final foodCategories = recipes
          .where((recipe) => !_isDrink(recipe))
          .map((recipe) => recipe.subcategory)
          .toSet()
          .toList()
        ..sort();

      return ['All', ...foodCategories];
    }

    final allCategories = recipes
        .map((recipe) => recipe.subcategory)
        .toSet()
        .toList()
      ..sort();

    return ['All', ...allCategories];
  }

  // CHANGE MAIN CATEGORY
  void _selectMainCategory(String category) {
    setState(() {
      _selectedMainCategory = category;
      _selectedSubcategory = 'All';
    });
  }

  // CHANGE SUBCATEGORY
  void _selectSubcategory(String category) {
    setState(() {
      _selectedSubcategory = category;
    });
  }

  // CHANGE QUANTITY INSIDE ORDER SUMMARY
  void _changeOrderQty(OrderCartItem item, int delta) {
    setState(() {
      item.quantity = math.max<int>(1, item.quantity + delta);
    });
  }

  // ADD PRODUCT TO ORDER
  void _addToOrder(Recipe recipe) {
    setState(() {
      const qty = 1;

      final existingIndex = _orderSummary.indexWhere(
        (order) => order.recipe.id == recipe.id,
      );

      if (existingIndex != -1) {
        _orderSummary[existingIndex].quantity += qty;
      } else {
        _orderSummary.add(
          OrderCartItem(
            recipe: recipe,
            quantity: qty,
          ),
        );
      }
    });
  }

  // REMOVE PRODUCT FROM ORDER
  void _removeOrderItem(OrderCartItem item) {
    setState(() {
      _orderSummary.remove(item);
      _customizations.remove(item);
    });
  }

  // DEFAULT CUSTOMIZATION FOR A RECIPE
  _ItemCustomization _defaultCustomization(Recipe recipe) {
    if (!_isDrink(recipe)) return _ItemCustomization();

    final isHot = recipe.subcategory.toLowerCase().contains('hot');
    return _ItemCustomization(
      temperature: isHot ? 'Hot' : 'Cold',
      ice: isHot ? null : 'Regular Ice',
      sugar: '100%',
    );
  }

  // EDIT PRODUCT DETAILS (HOT/COLD, ICE, SUGAR, NO STRAW, ADD-ONS, NOTES)
  Future<void> _editOrderItem(OrderCartItem item) async {
    final draft =
        (_customizations[item] ?? _defaultCustomization(item.recipe)).copy();
    final isDrink = _isDrink(item.recipe);

    final result = await showDialog<_ItemCustomization>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 520,
                  maxHeight: 640,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 18, 28, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // HEADER
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.recipe.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: BenzColors.darkEspresso,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(
                              Icons.close,
                              color: BenzColors.darkEspresso,
                            ),
                          ),
                        ],
                      ),
                      const Text(
                        'Edit order details',
                        style: TextStyle(
                          fontSize: 15,
                          color: BenzColors.darkEspresso,
                        ),
                      ),
                      const Divider(height: 28, color: Color(0xFFE8DDD8)),

                      // OPTIONS
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (isDrink) ...[
                                _optionSection(
                                  'Temperature',
                                  ['Hot', 'Cold'],
                                  draft.temperature,
                                  (value) => setDialogState(() {
                                    draft.temperature = value;
                                    if (value == 'Hot') {
                                      draft.ice = null;
                                    } else {
                                      draft.ice ??= 'Regular Ice';
                                    }
                                  }),
                                ),
                                if (draft.temperature == 'Cold')
                                  _optionSection(
                                    'Ice Level',
                                    const [
                                      'No Ice',
                                      'Less Ice',
                                      'Regular Ice',
                                      'Extra Ice',
                                    ],
                                    draft.ice,
                                    (value) => setDialogState(
                                      () => draft.ice = value,
                                    ),
                                  ),
                                _optionSection(
                                  'Sugar Level',
                                  const ['0%', '25%', '50%', '75%', '100%'],
                                  draft.sugar,
                                  (value) => setDialogState(
                                    () => draft.sugar = value,
                                  ),
                                ),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  activeThumbColor: BenzColors.primaryBrown,
                                  title: const Text(
                                    'No straw',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: BenzColors.darkEspresso,
                                    ),
                                  ),
                                  value: draft.noStraw,
                                  onChanged: (value) => setDialogState(
                                    () => draft.noStraw = value,
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],

                              // ADD-ONS (PLACEHOLDER - PRICE AND SOURCE TBD)
                              const Text(
                                'Add-ons',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: BenzColors.darkEspresso,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Placeholder only. Prices and add-on list are not defined yet.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: BenzColors.dateColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _addOnPlaceholders.map((addOn) {
                                  final selected =
                                      draft.addOns.contains(addOn);
                                  return _brownChip(
                                    label: '$addOn  (+₱--)',
                                    selected: selected,
                                    onTap: () => setDialogState(() {
                                      selected
                                          ? draft.addOns.remove(addOn)
                                          : draft.addOns.add(addOn);
                                    }),
                                  );
                                }).toList(),
                              ),

                              const SizedBox(height: 18),

                              // NOTES
                              const Text(
                                'Notes',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: BenzColors.darkEspresso,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                initialValue: draft.notes,
                                maxLines: 2,
                                onChanged: (value) => draft.notes = value,
                                decoration: InputDecoration(
                                  hintText: 'Special instructions...',
                                  filled: true,
                                  fillColor: const Color(0xFFFFF9F6),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFE8DDD8),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFE8DDD8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ACTIONS
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 46),
                                foregroundColor: BenzColors.darkEspresso,
                                side: const BorderSide(
                                  color: BenzColors.primaryBrown,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, draft),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 46),
                                backgroundColor: BenzColors.darkEspresso,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Save Changes'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result != null && mounted) {
      setState(() => _customizations[item] = result);
    }
  }

  // OPTION SECTION (TITLE + CHIPS)
  Widget _optionSection(
    String title,
    List<String> options,
    String? selected,
    ValueChanged<String> onSelected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: BenzColors.darkEspresso,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options
                .map(
                  (option) => _brownChip(
                    label: option,
                    selected: option == selected,
                    onTap: () => onSelected(option),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  // SELECTABLE CHIP
  Widget _brownChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? BenzColors.primaryBrown : const Color(0xFFFFF9F6),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? BenzColors.primaryBrown
                  : const Color(0xFFE0D2CC),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: selected ? Colors.white : BenzColors.darkEspresso,
            ),
          ),
        ),
      ),
    );
  }

  // SHOW PRODUCTION HISTORY POPUP (see ProductHistoryModal at the bottom of this file)
  void _showProductionHistory() {
    showDialog(
      context: context,
      builder: (_) => const ProductHistoryModal(),
    );
  }

  // CONFIRM ORDER
  Future<void> _confirmOrder() async {
    if (_isSubmitting) return;

    final error = MockDataHub.instance.productionError(_orderSummary);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }

    final totalCount = _orderSummary.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );

    final productTypes = _orderSummary.length;
    final now = DateTime.now();

    setState(() => _isSubmitting = true);
    try {
      final orderId = await MockDataHub.instance.executeProduction(
        _orderSummary,
        MockDataHub.instance.getSettings().allowProductionOverride,
      );

      if (!mounted) return;
      setState(() {
        _confirmedOrderId = orderId;
        _lastOrderedCount = totalCount;
        _lastProductTypes = productTypes;
        _confirmedAt = now;

        _orderSummary.clear();
        _customizations.clear();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    // ORDER CONFIRMATION SCREEN
    if (_confirmedOrderId != null) {
      final date = _confirmedAt ?? DateTime.now();

      final dateText =
          '${_month(date.month)} ${date.day}, ${date.year} | ${_time(date)}';

      return SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: _receiptDecoration(),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 34,
                          backgroundColor: Color(0xFFE5EDE0),
                          child: Icon(
                            Icons.check,
                            color: Color(0xFF507B4C),
                            size: 36,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Order Confirmed',
                                style: TextStyle(
                                  fontSize: 27,
                                  fontWeight: FontWeight.bold,
                                  color: BenzColors.darkEspresso,
                                ),
                              ),
                              const Text(
                                'Your order has been successfully processed.',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: BenzColors.primaryBrown,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 38,
                      vertical: 34,
                    ),
                    decoration: _receiptDecoration(),
                    child: Column(
                      children: [
                        const Text(
                          'ORDER REFERENCE ID',
                          style: TextStyle(
                            color: BenzColors.dateColor,
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        SelectableText(
                          _confirmedOrderId!,
                          style: const TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                            color: BenzColors.darkEspresso,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          dateText,
                          style: const TextStyle(
                            color: BenzColors.dateColor,
                          ),
                        ),
                        const SizedBox(height: 25),
                        const Divider(
                          color: BenzColors.primaryBrown,
                          thickness: 1.5,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _receiptStat(
                                'Products Ordered',
                                '$_lastProductTypes',
                                'product',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _receiptStat(
                                'Total Quantity',
                                '$_lastOrderedCount',
                                'item',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 22,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: 170,
                        height: 46,
                        child: ElevatedButton(
                          onPressed: () => setState(
                            () => _confirmedOrderId = null,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                BenzColors.darkEspresso,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('New Order'),
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () =>
                              widget.onViewInventory?.call(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                BenzColors.darkEspresso,
                            side: const BorderSide(
                              color: BenzColors.primaryBrown,
                            ),
                          ),
                          child: const Text('View Inventory'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // MAIN PRODUCTION SCREEN
    return AnimatedBuilder(
      animation: MockDataHub.instance,
      builder: (context, _) {
        final allRecipes = MockDataHub.instance
            .getRecipes()
            .where((recipe) => !recipe.isArchived)
            .toList();

        final subcategories = _getSubcategories(allRecipes);
        final query = _searchQuery.trim().toLowerCase();

        final filtered = allRecipes.where((recipe) {
          final matchesMainCategory =
              _selectedMainCategory == 'All' ||
              (_selectedMainCategory == 'Drink' &&
                  _isDrink(recipe)) ||
              (_selectedMainCategory == 'Food' &&
                  !_isDrink(recipe));

          final matchesSubcategory =
              _selectedSubcategory == 'All' ||
              recipe.subcategory.toLowerCase() ==
                  _selectedSubcategory.toLowerCase();

          final matchesSearch =
              query.isEmpty || recipe.name.toLowerCase().contains(query);

          return matchesMainCategory &&
              matchesSubcategory &&
              matchesSearch;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // PAGE TITLE (same style as the RECIPES header)
            const Text('PRODUCTION', style: BenzText.pageTitle),
            const SizedBox(height: 4),
            Text(
              '${filtered.length} ${filtered.length == 1 ? 'product' : 'products'}',
              style: BenzText.pageSubtitle,
            ),
            const SizedBox(height: 24),

            // LEFT: filters + products   |   RIGHT: order summary (top aligned with the ALL/DRINK/FOOD toggle)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT COLUMN
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // CATEGORY TABS + (shorter) SEARCH BAR + VIEW HISTORY (same row)
                        LayoutBuilder(
                          builder: (context, box) {
                            if (box.maxWidth < 760) {
                              // narrow screens: let the controls wrap onto two lines
                              return Wrap(
                                spacing: 16,
                                runSpacing: 12,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _buildMainCategoryNavigation(),
                                  SizedBox(
                                    width: math.max(220.0, box.maxWidth - 340),
                                    child: _buildSearchBar(),
                                  ),
                                  _buildViewHistoryButton(),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                _buildMainCategoryNavigation(),
                                const SizedBox(width: 16),
                                Expanded(child: _buildSearchBar()),
                                const SizedBox(width: 16),
                                _buildViewHistoryButton(),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 14),

                        // SUBCATEGORY NAVIGATION
                        _buildSubcategoryNavigation(subcategories),

                        const SizedBox(height: 14),

                        // PRODUCT CARDS
                        Expanded(
                          child: filtered.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No products found.',
                                    style: TextStyle(
                                      color: BenzColors.dateColor,
                                      fontSize: 14,
                                    ),
                                  ),
                                )
                              : SingleChildScrollView(
                                  child: Wrap(
                                    spacing: 16,
                                    runSpacing: 16,
                                    children: filtered
                                        .map(
                                          (recipe) =>
                                              _buildProductCard(recipe),
                                        )
                                        .toList(),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 24),

                  // ORDER SUMMARY (full height, wider)
                  SizedBox(
                    width: 400,
                    child: _buildOrderSummary(),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // VIEW HISTORY LINK
  Widget _buildViewHistoryButton() {
    return TextButton.icon(
      onPressed: _showProductionHistory,
      icon: const Icon(Icons.history_rounded, size: 18),
      label: const Text(
        'View History',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
        ),
      ),
      style: TextButton.styleFrom(
        foregroundColor: BenzColors.primaryBrown,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  // ORDER SUMMARY PANEL
  Widget _buildOrderSummary() {
    final totalQty = _orderSummary.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    final orderTotal = _orderSummary.fold<double>(
      0,
      (sum, item) => sum + item.quantity * item.recipe.price,
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BenzColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: BenzColors.cardShadow,
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order Summary',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const Divider(
            color: Color(0xFFE8DDD8),
            thickness: 1,
            height: 24,
          ),

          // ORDER ITEMS
          Expanded(
            child: _orderSummary.isEmpty
                ? const Center(
                    child: Text(
                      'No items added yet.',
                      style: TextStyle(
                        color: BenzColors.dateColor,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: _orderSummary.length,
                    separatorBuilder: (_, __) => const Divider(
                      color: Color(0xFFEFE7E3),
                      height: 18,
                      thickness: 1,
                    ),
                    itemBuilder: (context, index) {
                      final item = _orderSummary[index];
                      final customization = _customizations[item];
                      final details = customization?.summary ?? '';

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            // EDIT BUTTON
                            SizedBox(
                              width: 28,
                              height: 28,
                              child: IconButton(
                                onPressed: () => _editOrderItem(item),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 17,
                                  color: BenzColors.primaryBrown,
                                ),
                                tooltip: 'Edit item',
                              ),
                            ),

                            const SizedBox(width: 5),

                            // PRODUCT NAME, DETAILS AND PRICE
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.recipe.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (details.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      details,
                                      style: const TextStyle(
                                        color: BenzColors.dateColor,
                                        fontSize: 11,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    '₱${(item.quantity * item.recipe.price).toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: BenzColors.primaryBrown,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // MINUS BUTTON
                            _buildOrderQtyButton(
                              icon: Icons.remove,
                              onPressed: () => _changeOrderQty(item, -1),
                            ),

                            const SizedBox(width: 6),

                            // QUANTITY
                            SizedBox(
                              width: 18,
                              child: Text(
                                '${item.quantity}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                            const SizedBox(width: 6),

                            // PLUS BUTTON
                            _buildOrderQtyButton(
                              icon: Icons.add,
                              onPressed: () => _changeOrderQty(item, 1),
                            ),

                            const SizedBox(width: 4),

                            // DELETE BUTTON
                            SizedBox(
                              width: 28,
                              height: 28,
                              child: IconButton(
                                onPressed: () => _removeOrderItem(item),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: Colors.redAccent,
                                ),
                                tooltip: 'Remove item',
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),

          const Divider(
            color: Color(0xFFE8DDD8),
            thickness: 1,
            height: 24,
          ),

          // ORDER TOTAL
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Order Total:',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: BenzColors.darkEspresso,
                ),
              ),
              Text(
                '₱${orderTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: BenzColors.darkEspresso,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // TOTAL QUANTITY
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Quantity:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: BenzColors.darkEspresso,
                ),
              ),
              Text(
                '$totalQty ${totalQty == 1 ? 'Item' : 'Items'}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: BenzColors.darkEspresso,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // CONFIRM ORDER
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _orderSummary.isEmpty ? null : _confirmOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: BenzColors.primaryBrown,
                disabledBackgroundColor:
                    BenzColors.primaryBrown.withValues(alpha: 0.4),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Confirm Order',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SEARCH BAR (same size/text as the Recipes search bar)
  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _searchQuery = value),
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: 'Search recipes...',
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        filled: true,
        fillColor: Colors.white,
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 18),
                color: BenzColors.dateColor,
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: Colors.grey.shade500)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: Colors.grey.shade500)),
      ),
    );
  }

  // MAIN CATEGORY NAVIGATION (ALL / DRINK / FOOD) - same size as Recipes
  Widget _buildMainCategoryNavigation() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildMainCategoryButton(label: 'ALL', icon: Icons.menu_book_rounded),
          _buildMainCategoryButton(label: 'DRINK', icon: Icons.local_cafe_outlined),
          _buildMainCategoryButton(label: 'FOOD', icon: Icons.restaurant),
        ],
      ),
    );
  }

  // INDIVIDUAL MAIN CATEGORY BUTTON
  Widget _buildMainCategoryButton({
    required String label,
    required IconData icon,
  }) {
    final category = label == 'ALL'
        ? 'All'
        : label == 'DRINK'
            ? 'Drink'
            : 'Food';

    final isSelected = _selectedMainCategory == category;
    final fg = isSelected ? Colors.white : Colors.black87;

    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: () => _selectMainCategory(category),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? BenzColors.primaryBrown : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: fg)),
          ],
        ),
      ),
    );
  }

  // SUBCATEGORY NAVIGATION (pills) - same size as Recipes
  Widget _buildSubcategoryNavigation(
    List<String> subcategories,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: subcategories.map((category) {
          final isSelected = _selectedSubcategory == category;
          return Padding(
            padding: const EdgeInsets.only(right: 10, bottom: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: () => _selectSubcategory(category),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? BenzColors.primaryBrown : Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: isSelected
                      ? null
                      : const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3))],
                ),
                child: Text(
                  category,
                  style: TextStyle(
                    fontSize: 13,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // SMALL ORDER SUMMARY QUANTITY BUTTON (BROWN-TINTED BACKGROUND)
  Widget _buildOrderQtyButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 28,
      height: 28,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFF3E1DA),
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          side: const BorderSide(
            color: BenzColors.primaryBrown,
            width: 1,
          ),
        ),
        child: Icon(
          icon,
          size: 15,
          color: BenzColors.primaryBrown,
        ),
      ),
    );
  }

  // RECEIPT DECORATION
  BoxDecoration _receiptDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 7,
            offset: Offset(0, 3),
          ),
        ],
      );

  // RECEIPT STATISTICS
  Widget _receiptStat(
    String title,
    String value,
    String unit,
  ) {
    final count = int.tryParse(value) ?? 0;
    final formattedUnit = count == 1 ? unit : '${unit}s';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: BenzColors.dateColor,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 6),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: const TextStyle(
                  fontSize: 28,
                  color: BenzColors.darkEspresso,
                ),
              ),
              TextSpan(
                text: ' $formattedUnit',
                style: const TextStyle(
                  fontSize: 14,
                  color: BenzColors.darkEspresso,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // DATE FORMATTING
  String _month(int m) => const [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ][m - 1];

  String _time(DateTime d) =>
      '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';

  // PRODUCT CARD
  Widget _buildProductCard(Recipe recipe) {
    return Container(
      width: 180,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BenzColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 150,
            height: 150,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  recipe.imageUrl.isEmpty
                      ? const ColoredBox(
                          color: Color(0xFFF3E8E6),
                          child: Center(
                            child: Icon(
                              Icons.local_cafe,
                              size: 52,
                              color: BenzColors.primaryBrown,
                            ),
                          ),
                        )
                      : Image.network(
                          recipe.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const ColoredBox(
                            color: Color(0xFFF3E8E6),
                            child: Center(
                              child: Icon(
                                Icons.local_cafe,
                                size: 52,
                                color: BenzColors.primaryBrown,
                              ),
                            ),
                          ),
                        ),

                  // CATEGORY LABEL ON IMAGE
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        // Softer, lighter brown (raise alpha toward 1.0 for a darker tag)
                        color: BenzColors.primaryBrown.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        recipe.subcategory,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            recipe.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),

          const SizedBox(height: 4),

          Text(
            '₱${recipe.price}',
            style: const TextStyle(
              color: BenzColors.primaryBrown,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          // ADD TO ORDER BUTTON
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => _addToOrder(recipe),
              style: ElevatedButton.styleFrom(
                backgroundColor: BenzColors.secondary,
                minimumSize: const Size(
                  double.infinity,
                  36,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Add to Order',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// PRODUCT HISTORY MODAL (calendar filter + editable logs)
// ---------------------------------------------------------------------------
class ProductHistoryModal extends StatefulWidget {
  const ProductHistoryModal({super.key});

  @override
  State<ProductHistoryModal> createState() => _ProductHistoryModalState();
}

class _ProductHistoryModalState extends State<ProductHistoryModal> {
  DateTime? _filterDate; // null = show everything

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _dateOnly(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';

  String _timeText(DateTime d) =>
      '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      helpText: 'Filter production history by date',
    );
    if (picked != null && mounted) setState(() => _filterDate = picked);
  }

  Future<void> _editRecord(ProductionRecord record) async {
    // 1) Time restriction: 7 days from the log's date.
    if (!record.isEditable) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Edit not allowed'),
          content: const Text('Logs older than 7 days cannot be edited.'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    // 2) Change the unit count.
    final newQuantity = await showDialog<int>(
      context: context,
      builder: (_) => _EditUnitsDialog(record: record),
    );
    if (newQuantity == null || !mounted || newQuantity == record.quantity) return;

    // 3) Ask why it was changed.
    final comment = await showDialog<String>(
      context: context,
      builder: (_) => _EditCommentDialog(
        recipeName: record.recipeName,
        oldQuantity: record.quantity,
        newQuantity: newQuantity,
      ),
    );
    if (comment == null || !mounted) return;

    // 4) Send edit to Django backend and show feedback.
    try {
      final ok = await MockDataHub.instance.updateProductionRecord(
        record.id,
        newQuantity,
        comment,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Production log updated.' : 'Could not update this log.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        width: 580,
        height: 616,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 18, 28, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER: title + calendar filter + close
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Product History',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: BenzColors.darkEspresso,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Filter by date',
                    onPressed: _pickDate,
                    style: IconButton.styleFrom(
                      backgroundColor: _filterDate != null
                          ? BenzColors.primaryBrown.withValues(alpha: 0.14)
                          : null,
                    ),
                    icon: const Icon(
                      Icons.calendar_month_rounded,
                      size: 28,
                      color: BenzColors.primaryBrown,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 28, color: BenzColors.darkEspresso),
                  ),
                ],
              ),

              // SUBTITLE / ACTIVE FILTER
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: _filterDate == null
                    ? const Text(
                        'Recent Production History',
                        style: TextStyle(fontSize: 17, color: BenzColors.darkEspresso),
                      )
                    : Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Showing ${_dateOnly(_filterDate!)}',
                              style: const TextStyle(fontSize: 17, color: BenzColors.darkEspresso),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => setState(() => _filterDate = null),
                            style: TextButton.styleFrom(
                              foregroundColor: BenzColors.primaryBrown,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(0, 28),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Clear filter'),
                          ),
                        ],
                      ),
              ),

              const SizedBox(height: 20),

              // HISTORY LIST (rebuilds when a log is edited)
              Expanded(
                child: AnimatedBuilder(
                  animation: MockDataHub.instance,
                  builder: (context, _) {
                    final records = MockDataHub.instance
                        .getHistory()
                        .where((r) => _filterDate == null || _sameDay(r.timestamp, _filterDate!))
                        .toList()
                      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

                    if (records.isEmpty) {
                      return Center(
                        child: Text(
                          _filterDate == null
                              ? 'No production history yet.'
                              : 'No production on this date.',
                          style: const TextStyle(color: BenzColors.dateColor, fontSize: 14),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) => _historyRow(records[index]),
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

  Widget _historyRow(ProductionRecord r) {
    return Row(
      children: [
        // PRODUCT ICON
        Container(
          width: 49,
          height: 51,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF9F6),
            border: Border.all(color: BenzColors.darkEspresso, width: 0.8),
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(color: Color(0x22000000), blurRadius: 3, offset: Offset(0, 2)),
            ],
          ),
          child: const Icon(Icons.local_cafe_rounded, color: BenzColors.primaryBrown, size: 27),
        ),

        const SizedBox(width: 20),

        // NAME / QUANTITY / DATE / COMMENT
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${r.quantity} units · ${r.recipeName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, color: BenzColors.darkEspresso),
              ),
              const SizedBox(height: 3),
              Text(
                '${_dateOnly(r.timestamp)} · ${_timeText(r.timestamp)}',
                style: const TextStyle(fontSize: 15, color: BenzColors.dateColor),
              ),
              if (r.isEdited && r.comment != null) ...[
                const SizedBox(height: 3),
                Text(
                  'Edited (was ${r.originalQuantity}): ${r.comment}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: BenzColors.darkEspresso,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(width: 8),

        // STATUS
        Container(
          width: 90,
          height: 29,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: r.isEdited ? BenzColors.lowStockBg : const Color(0xFFD0CACA),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            r.isEdited ? 'Edited' : 'Produced',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: BenzColors.darkEspresso,
            ),
          ),
        ),

        // EDIT BUTTON
        IconButton(
          tooltip: 'Edit log',
          onPressed: () => _editRecord(r),
          icon: const Icon(Icons.edit_outlined, size: 20, color: BenzColors.primaryBrown),
        ),
      ],
    );
  }
}

/// Step 1 of editing: change the unit count. Pops the new quantity (int) or null.
class _EditUnitsDialog extends StatefulWidget {
  final ProductionRecord record;
  const _EditUnitsDialog({required this.record});

  @override
  State<_EditUnitsDialog> createState() => _EditUnitsDialogState();
}

class _EditUnitsDialogState extends State<_EditUnitsDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.record.quantity}');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _next() {
    final n = int.tryParse(_ctrl.text.trim());
    if (n == null || n <= 0) {
      setState(() => _error = 'Enter a whole number greater than 0.');
      return;
    }
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Edit production log'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.record.recipeName, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Units produced', errorText: _error),
            onSubmitted: (_) => _next(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _next, child: const Text('Next')),
      ],
    );
  }
}

/// Step 2 of editing: reason for the change. Pops the comment (String) or null.
class _EditCommentDialog extends StatefulWidget {
  final String recipeName;
  final int oldQuantity;
  final int newQuantity;
  const _EditCommentDialog({
    required this.recipeName,
    required this.oldQuantity,
    required this.newQuantity,
  });

  @override
  State<_EditCommentDialog> createState() => _EditCommentDialogState();
}

class _EditCommentDialogState extends State<_EditCommentDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _ctrl.text.trim().isNotEmpty;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Why was this changed?'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.recipeName}: ${widget.oldQuantity} -> ${widget.newQuantity} units'),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              autofocus: true,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Comment (required)',
                hintText: 'e.g. Miscounted the batch',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: hasText ? () => Navigator.pop(context, _ctrl.text.trim()) : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}