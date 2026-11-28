

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

import '../../data/models/models.dart';

import '../../data/repositories/mock_repository.dart';




/// One corner radius for every card / table / dialog in the app.

const double kCardRadius = 20;

const double kFieldRadius = 14;



/// Units available when adding / editing an ingredient.

const List<String> kUnits = ['kg', 'g', 'L', 'mL', 'Pcs'];



const Color _fieldFill = Color(0xFFF4EFE6);

const Color _dialogBg = Color(0xFFFFFDF9);



String _fmt(num v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');



enum _StatusFilter { all, inStock, lowStock, outOfStock }



extension on _StatusFilter {

  String get label {

    switch (this) {

      case _StatusFilter.all:

        return 'All';

      case _StatusFilter.inStock:

        return 'In stock';

      case _StatusFilter.lowStock:

        return 'Low stock';

      case _StatusFilter.outOfStock:

        return 'Out of stock';

    }

  }

}



/// Confirms and deletes an ingredient. Returns true if it was deleted.

Future<bool> _deleteIngredient(BuildContext context, Ingredient item) async {

  final confirmed = await showDialog<bool>(

    context: context,

    builder: (ctx) => AlertDialog(

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),

      title: const Text('Delete ingredient?'),

      content: Text('Delete ${item.name}? Ingredients used in recipes cannot be removed.'),

      actions: [

        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),

        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),

      ],

    ),

  );

  if (confirmed != true) return false;



  final used = MockDataHub.instance

      .getRecipes()

      .any((r) => r.ingredients.any((part) => part.ingredientId == item.id));

  if (used) {

    if (context.mounted) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(content: Text('This ingredient is used by a recipe.')),

      );

    }

    return false;

  }



  try {

    await MockDataHub.instance.deleteIngredient(item.id);

    if (context.mounted) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(content: Text('Ingredient deleted successfully!')),

      );

    }

  } catch (e) {

    if (context.mounted) {

      ScaffoldMessenger.of(context).showSnackBar(

        SnackBar(content: Text('Failed to delete ingredient: $e')),

      );

    }

    return false;

  }



  return true;

}



class InventoryScreen extends StatefulWidget {

  const InventoryScreen({super.key});

  @override

  State<InventoryScreen> createState() => _InventoryScreenState();

}



class _InventoryScreenState extends State<InventoryScreen> {

  String _searchQuery = '';

  _StatusFilter _filter = _StatusFilter.all;



  @override

  void initState() {

    super.initState();

    MockDataHub.instance.loadIngredients();
  }

  bool _matchesFilter(Ingredient i) {

    switch (_filter) {

      case _StatusFilter.all:

        return true;

      case _StatusFilter.inStock:

        return i.status == StockStatus.inStock;

      case _StatusFilter.lowStock:

        return i.status == StockStatus.lowStock;

      case _StatusFilter.outOfStock:

        return i.status == StockStatus.outOfStock;

    }

  }



  @override

  Widget build(BuildContext context) {

    return AnimatedBuilder(

      animation: MockDataHub.instance,

      builder: (context, _) {

        final all = MockDataHub.instance.getIngredients();

        final filtered = all

            .where((i) => i.name.toLowerCase().contains(_searchQuery.toLowerCase()))

            .where(_matchesFilter)

            .toList();



        final countLabel = filtered.length == all.length

            ? '${all.length} ${all.length == 1 ? 'item' : 'items'}'

            : '${filtered.length} of ${all.length} items';



        return SingleChildScrollView(

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              const Text('INVENTORY', style: BenzText.pageTitle),

              const SizedBox(height: 4),

              Text(countLabel, style: BenzText.pageSubtitle),

              const SizedBox(height: 24),

              Row(

                children: [

                  ElevatedButton.icon(

                    onPressed: () => showDialog(context: context, builder: (_) => const AddIngredientDialog()),

                    icon: const Icon(Icons.add_rounded, color: Colors.white, size: 26),

                    label: const Text(

                      'Add Item',

                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),

                    ),

                    style: ElevatedButton.styleFrom(

                      backgroundColor: BenzColors.primaryBrown,

                      elevation: 6,

                      minimumSize: const Size(0, 56),

                      padding: const EdgeInsets.symmetric(horizontal: 28),

                      shape: const StadiumBorder(),

                    ),

                  ),

                  const SizedBox(width: 16),

                  Expanded(

                    child: Container(

                      height: 56,

                      padding: const EdgeInsets.symmetric(horizontal: 20),

                      decoration: BoxDecoration(

                        color: BenzColors.white,

                        borderRadius: BorderRadius.circular(28),

                        border: Border.all(color: BenzColors.paleBeige),

                      ),

                      child: TextField(

                        onChanged: (val) => setState(() => _searchQuery = val),

                        decoration: const InputDecoration(

                          icon: Icon(Icons.search),

                          hintText: 'Search ingredients...',

                          border: InputBorder.none,

                        ),

                      ),

                    ),

                  ),

                ],

              ),

              const SizedBox(height: 24),

              Container(

                decoration: BoxDecoration(

                  color: BenzColors.white,

                  borderRadius: BorderRadius.circular(kCardRadius),

                  boxShadow: const [BoxShadow(color: BenzColors.cardShadow, blurRadius: 12)],

                ),

                child: ClipRRect(

                  borderRadius: BorderRadius.circular(kCardRadius),

                  child: Column(

                    children: [

                      _tableHeader(),

                      if (filtered.isEmpty)

                        const Padding(

                          padding: EdgeInsets.all(32),

                          child: Center(child: Text('No ingredients found')),

                        )

                      else

                        ListView.separated(

                          shrinkWrap: true,

                          physics: const NeverScrollableScrollPhysics(),

                          itemCount: filtered.length,

                          separatorBuilder: (_, __) => const Divider(height: 1),

                          itemBuilder: (context, idx) => _tableRow(context, filtered[idx]),

                        ),

                    ],

                  ),

                ),

              ),

              const SizedBox(height: 24),

            ],

          ),

        );

      },

    );

  }



  Widget _tableHeader() {

    const headStyle = TextStyle(fontWeight: FontWeight.bold, color: BenzColors.primaryBrown);

    final active = _filter != _StatusFilter.all;



    return Container(

      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),

      color: const Color(0xFFF3E8E6),

      child: Row(

        children: [

          const Expanded(flex: 3, child: Text('Item Name', style: headStyle)),

          const Expanded(flex: 2, child: Text('Stock', style: headStyle)),

          const Expanded(flex: 2, child: Text('Reorder at', style: headStyle)),

          Expanded(

            flex: 2,

            child: Align(

              alignment: Alignment.centerLeft,

              child: PopupMenuButton<_StatusFilter>(

                tooltip: 'Filter by status',

                initialValue: _filter,

                onSelected: (v) => setState(() => _filter = v),

                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

                itemBuilder: (_) => _StatusFilter.values

                    .map((f) => PopupMenuItem(value: f, child: Text(f.label)))

                    .toList(),

                child: Container(

                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),

                  decoration: BoxDecoration(

                    color: active ? BenzColors.primaryBrown.withValues(alpha: 0.14) : null,

                    borderRadius: BorderRadius.circular(16),

                  ),

                  child: Row(

                    mainAxisSize: MainAxisSize.min,

                    children: [

                      Text(active ? 'Status: ${_filter.label}' : 'Status', style: headStyle),

                      const SizedBox(width: 4),

                      const Icon(Icons.filter_list_rounded, size: 18, color: BenzColors.primaryBrown),

                    ],

                  ),

                ),

              ),

            ),

          ),

          const SizedBox(width: 120, child: Text('Action', textAlign: TextAlign.center, style: headStyle)),

        ],

      ),

    );

  }



  Widget _tableRow(BuildContext context, Ingredient item) {

    final isOut = item.status == StockStatus.outOfStock;

    final isIn = item.status == StockStatus.inStock;



    return Padding(

      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),

      child: Row(

        children: [

          Expanded(flex: 3, child: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600))),

          Expanded(flex: 2, child: Text('${_fmt(item.currentStock)} ${item.unit}')),

          Expanded(flex: 2, child: Text('${_fmt(item.reorderThreshold)} ${item.reorderUnit}')),

          Expanded(

            flex: 2,

            child: Align(

              alignment: Alignment.centerLeft,

              child: Container(

                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),

                decoration: BoxDecoration(

                  color: isOut ? BenzColors.dangerBg : isIn ? BenzColors.inStockBg : BenzColors.lowStockBg,

                  borderRadius: BorderRadius.circular(16),

                ),

                child: Text(

                  isOut ? 'Out of stock' : isIn ? 'In stock' : 'Low stock',

                  style: TextStyle(

                    color: isOut ? BenzColors.dangerText : isIn ? BenzColors.inStockText : BenzColors.lowStockText,

                    fontSize: 12,

                    fontWeight: FontWeight.bold,

                  ),

                ),

              ),

            ),

          ),

          SizedBox(

            width: 120,

            child: Row(

              mainAxisAlignment: MainAxisAlignment.center,

              children: [

                _ActionPill(

                  tooltip: 'Edit',

                  icon: Icons.edit_outlined,

                  background: const Color(0xFFF6EFEA),

                  foreground: BenzColors.primaryBrown,

                  borderColor: const Color(0xFFD9C3B8),

                  onTap: () => showDialog(

                    context: context,

                    builder: (_) => EditIngredientDialog(ingredient: item),

                  ),

                ),

                const SizedBox(width: 8),

                _ActionPill(

                  tooltip: 'Delete',

                  icon: Icons.delete_outline,

                  background: const Color(0xFFFBD5D5),

                  foreground: BenzColors.dangerText,

                  borderColor: const Color(0xFFF0A9A9),

                  onTap: () => _deleteIngredient(context, item),

                ),

              ],

            ),

          ),

        ],

      ),

    );

  }

}



class _ActionPill extends StatelessWidget {

  final IconData icon;

  final String tooltip;

  final Color background;

  final Color foreground;

  final Color borderColor;

  final VoidCallback onTap;



  const _ActionPill({

    required this.icon,

    required this.tooltip,

    required this.background,

    required this.foreground,

    required this.borderColor,

    required this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return Tooltip(

      message: tooltip,

      child: Material(

        color: background,

        shape: StadiumBorder(side: BorderSide(color: borderColor)),

        child: InkWell(

          customBorder: const StadiumBorder(),

          onTap: onTap,

          child: Padding(

            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),

            child: Icon(icon, size: 18, color: foreground),

          ),

        ),

      ),

    );

  }

}



// ---------------------------------------------------------------------------

// Shared dialog pieces

// ---------------------------------------------------------------------------

InputDecoration _fieldDecoration() => InputDecoration(

      filled: true,

      fillColor: _fieldFill,

      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),

      border: OutlineInputBorder(

        borderRadius: BorderRadius.circular(kFieldRadius),

        borderSide: BorderSide(color: BenzColors.primaryBrown.withValues(alpha: 0.5)),

      ),

      enabledBorder: OutlineInputBorder(

        borderRadius: BorderRadius.circular(kFieldRadius),

        borderSide: BorderSide(color: BenzColors.primaryBrown.withValues(alpha: 0.5)),

      ),

      focusedBorder: OutlineInputBorder(

        borderRadius: BorderRadius.circular(kFieldRadius),

        borderSide: const BorderSide(color: BenzColors.primaryBrown, width: 1.5),

      ),

    );



class _FieldLabel extends StatelessWidget {

  final String text;

  const _FieldLabel(this.text);



  @override

  Widget build(BuildContext context) => Padding(

        padding: const EdgeInsets.only(bottom: 8),

        child: Text(text, style: const TextStyle(fontSize: 16, color: BenzColors.darkEspresso)),

      );

}



class _UnitDropdown extends StatelessWidget {

  final String value;

  final List<String> units;

  final ValueChanged<String> onChanged;



  const _UnitDropdown({required this.value, required this.units, required this.onChanged});



  @override

  Widget build(BuildContext context) {

    return Container(

      height: 56,

      padding: const EdgeInsets.symmetric(horizontal: 12),

      decoration: BoxDecoration(

        color: _fieldFill,

        borderRadius: BorderRadius.circular(kFieldRadius),

        border: Border.all(color: BenzColors.primaryBrown.withValues(alpha: 0.5)),

      ),

      child: DropdownButtonHideUnderline(

        child: DropdownButton<String>(

          value: value,

          borderRadius: BorderRadius.circular(kFieldRadius),

          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: BenzColors.primaryBrown),

          items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),

          onChanged: (v) {

            if (v != null) onChanged(v);

          },

        ),

      ),

    );

  }

}



class _AmountField extends StatelessWidget {

  final String label;

  final TextEditingController controller;

  final String unit;

  final List<String> units;

  final ValueChanged<String> onUnitChanged;



  const _AmountField({

    required this.label,

    required this.controller,

    required this.unit,

    required this.units,

    required this.onUnitChanged,

  });



  @override

  Widget build(BuildContext context) {

    return Column(

      crossAxisAlignment: CrossAxisAlignment.start,

      children: [

        _FieldLabel(label),

        Row(

          children: [

            Expanded(

              child: TextField(

                controller: controller,

                keyboardType: const TextInputType.numberWithOptions(decimal: true),

                decoration: _fieldDecoration(),

              ),

            ),

            const SizedBox(width: 10),

            _UnitDropdown(value: unit, units: units, onChanged: onUnitChanged),

          ],

        ),

      ],

    );

  }

}



class _CategoryToggle extends StatelessWidget {

  final String value;

  final ValueChanged<String> onChanged;

  const _CategoryToggle({required this.value, required this.onChanged});



  @override

  Widget build(BuildContext context) {

    return Row(

      children: [

        for (final c in kItemCategories) ...[

          Expanded(

            child: GestureDetector(

              onTap: () => onChanged(c),

              child: Container(

                height: 52,

                alignment: Alignment.center,

                decoration: BoxDecoration(

                  color: value == c ? BenzColors.primaryBrown : _fieldFill,

                  borderRadius: BorderRadius.circular(kFieldRadius),

                  border: Border.all(color: BenzColors.primaryBrown.withValues(alpha: 0.5)),

                ),

                child: Text(

                  c,

                  style: TextStyle(

                    fontWeight: FontWeight.bold,

                    color: value == c ? Colors.white : BenzColors.darkEspresso,

                  ),

                ),

              ),

            ),

          ),

          if (c != kItemCategories.last) const SizedBox(width: 12),

        ],

      ],

    );

  }

}



Widget _dialogHeader(BuildContext context, String title, {String? subtitle, bool showClose = false}) {

  return Padding(

    padding: const EdgeInsets.fromLTRB(32, 24, 24, 14),

    child: Row(

      crossAxisAlignment: CrossAxisAlignment.start,

      children: [

        Expanded(

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Text(

                title,

                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: BenzColors.darkEspresso),

              ),

              if (subtitle != null)

                Text(subtitle, style: const TextStyle(fontSize: 15, color: BenzColors.darkEspresso)),

            ],

          ),

        ),

        if (showClose)

          IconButton(

            icon: const Icon(Icons.close_rounded, size: 28),

            onPressed: () => Navigator.pop(context),

          ),

      ],

    ),

  );

}



/// Shows a snackbar and returns false if the threshold unit can't be compared to the stock unit.

bool _unitsCompatible(BuildContext context, String stockUnit, String reorderUnit) {

  if (convertUnit(1, reorderUnit, stockUnit) != null) return true;

  ScaffoldMessenger.of(context).showSnackBar(

    SnackBar(content: Text('Cannot compare $reorderUnit with $stockUnit. Use the same type of unit (weight, volume or pieces).')),

  );

  return false;

}



// ---------------------------------------------------------------------------

// ADD dialog

// ---------------------------------------------------------------------------

class AddIngredientDialog extends StatefulWidget {

  const AddIngredientDialog({super.key});

  @override

  State<AddIngredientDialog> createState() => _AddIngredientDialogState();

}



class _AddIngredientDialogState extends State<AddIngredientDialog> {

  final _nameCtrl = TextEditingController();

  final _stockCtrl = TextEditingController();

  final _reorderCtrl = TextEditingController();

  String _selectedUnit = 'kg';

  String reorderUnit = 'kg';

  String selectedCategory = 'Ingredient';



  @override

  void dispose() {

    _nameCtrl.dispose();

    _stockCtrl.dispose();

    _reorderCtrl.dispose();

    super.dispose();

  }



  Future<void> _save() async {

    final stock = double.tryParse(_stockCtrl.text);

    final threshold = double.tryParse(_reorderCtrl.text);



    // Validate inputs

    if (_nameCtrl.text.trim().isEmpty ||

        stock == null ||

        threshold == null ||

        stock < 0 ||

        threshold < 0) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text(

            'Enter a name and valid non-negative stock and reorder threshold.',

          ),

        ),

      );

      return;

    }



    // Validate unit compatibility

    if (!_unitsCompatible(context, _selectedUnit, reorderUnit)) {

      return;

    }



    try {

      // Repository sends the ingredient to Django.

      // Django generates the actual database ID.

      await MockDataHub.instance.addIngredient(

        Ingredient(

          id: '',

          name: _nameCtrl.text.trim(),

          currentStock: stock,

          reorderThreshold: threshold,

          unit: _selectedUnit,

          reorderUnit: reorderUnit,

          category: selectedCategory,

        ),

      );



      if (!mounted) return;



      Navigator.pop(context);



      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text('Ingredient added successfully!'),

        ),

      );

    } catch (e) {

      if (!mounted) return;



      ScaffoldMessenger.of(context).showSnackBar(

        SnackBar(

          content: Text('Failed to add ingredient: $e'),

        ),

      );

    }

  }



  @override

  Widget build(BuildContext context) {

    return Dialog(

      backgroundColor: _dialogBg,

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),

      child: ConstrainedBox(

        constraints: const BoxConstraints(maxWidth: 680),

        child: SingleChildScrollView(

          child: Column(

            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              _dialogHeader(context, 'ADD NEW ITEM', subtitle: 'Create a new ingredient'),

              const Divider(height: 1, color: BenzColors.darkEspresso),

              Padding(

                padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),

                child: Column(

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [

                    const _FieldLabel('Item name'),

                    TextField(controller: _nameCtrl, decoration: _fieldDecoration()),

                    const SizedBox(height: 22),

                    const _FieldLabel('Category'),

                    _CategoryToggle(

                      value: selectedCategory,

                      onChanged: (c) => setState(() => selectedCategory = c),

                    ),

                    const SizedBox(height: 22),

                    Row(

                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [

                        Expanded(

                          child: _AmountField(

                            label: 'Current stock',

                            controller: _stockCtrl,

                            unit: _selectedUnit,

                            units: kUnits,

                            onUnitChanged: (u) => setState(() => _selectedUnit = u),

                          ),

                        ),

                        const SizedBox(width: 20),

                        Expanded(

                          child: _AmountField(

                            label: 'Reorder Threshold',

                            controller: _reorderCtrl,

                            unit: reorderUnit,

                            units: kUnits,

                            onUnitChanged: (u) => setState(() => reorderUnit = u),

                          ),

                        ),

                      ],

                    ),

                    const SizedBox(height: 28),

                    Row(

                      mainAxisAlignment: MainAxisAlignment.end,

                      children: [

                        OutlinedButton(

                          onPressed: () => Navigator.pop(context),

                          style: OutlinedButton.styleFrom(

                            foregroundColor: BenzColors.darkEspresso,

                            side: const BorderSide(color: BenzColors.darkEspresso),

                            shape: const StadiumBorder(),

                            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),

                          ),

                          child: const Text('CANCEL', style: TextStyle(fontWeight: FontWeight.bold)),

                        ),

                        const SizedBox(width: 16),

                        ElevatedButton(

                          onPressed: _save,

                          style: ElevatedButton.styleFrom(

                            backgroundColor: BenzColors.primaryBrown,

                            shape: const StadiumBorder(),

                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),

                          ),

                          child: const Text('SAVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),

                        ),

                      ],

                    ),

                  ],

                ),

              ),

            ],

          ),

        ),

      ),

    );

  }

}



// ---------------------------------------------------------------------------

// EDIT dialog (name, stock, reorder threshold, unit, delete)

// ---------------------------------------------------------------------------

class EditIngredientDialog extends StatefulWidget {

  final Ingredient ingredient;

  const EditIngredientDialog({super.key, required this.ingredient});

  @override

  State<EditIngredientDialog> createState() => _EditIngredientDialogState();

}



class _EditIngredientDialogState extends State<EditIngredientDialog> {

  late final TextEditingController _nameCtrl;

  late final TextEditingController _stockCtrl;

  late final TextEditingController _reorderCtrl;

  late String _selectedUnit;

  late String reorderUnit;

  late String selectedCategory;

  late final List<String> _units;



  @override

  void initState() {

    super.initState();

    final ing = widget.ingredient;

    _nameCtrl = TextEditingController(text: ing.name);

    _stockCtrl = TextEditingController(text: _fmt(ing.currentStock));

    _reorderCtrl = TextEditingController(text: _fmt(ing.reorderThreshold));

    _selectedUnit = ing.unit;

    reorderUnit = ing.reorderUnit;

    selectedCategory = ing.category;

    _units = {...kUnits, ing.unit, ing.reorderUnit}.toList();

  }



  @override

  void dispose() {

    _nameCtrl.dispose();

    _stockCtrl.dispose();

    _reorderCtrl.dispose();

    super.dispose();

  }



  Future<void> _save() async {

    final stock = double.tryParse(_stockCtrl.text);

    final threshold = double.tryParse(_reorderCtrl.text);



    if (_nameCtrl.text.trim().isEmpty ||

        stock == null ||

        threshold == null ||

        stock < 0 ||

        threshold < 0) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text('Enter a name and valid non-negative stock and reorder threshold.'),

        ),

      );

      return;

    }



    if (!_unitsCompatible(context, _selectedUnit, reorderUnit)) return;



    widget.ingredient.name = _nameCtrl.text.trim();

    widget.ingredient.currentStock = stock;

    widget.ingredient.reorderThreshold = threshold;

    widget.ingredient.unit = _selectedUnit;

    widget.ingredient.reorderUnit = reorderUnit;

    widget.ingredient.category = selectedCategory;



    try {

      await MockDataHub.instance.updateIngredient(widget.ingredient);



      if (!mounted) return;



      Navigator.pop(context);



      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(content: Text('Ingredient updated successfully!')),

      );

    } catch (e) {

      if (!mounted) return;



      ScaffoldMessenger.of(context).showSnackBar(

        SnackBar(content: Text('Failed to update ingredient: $e')),

      );

    }

  }



  Future<void> _delete() async {

    final deleted = await _deleteIngredient(context, widget.ingredient);

    if (deleted && mounted) Navigator.pop(context);

  }



  @override

  Widget build(BuildContext context) {

    return Dialog(

      backgroundColor: _dialogBg,

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),

      child: ConstrainedBox(

        constraints: const BoxConstraints(maxWidth: 560),

        child: SingleChildScrollView(

          child: Column(

            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              _dialogHeader(context, 'Edit Ingredient', showClose: true),

              const Divider(height: 1, color: BenzColors.darkEspresso),

              Padding(

                padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),

                child: Column(

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [

                    const _FieldLabel('Item name'),

                    TextField(controller: _nameCtrl, decoration: _fieldDecoration()),

                    const SizedBox(height: 20),

                    const _FieldLabel('Category'),

                    _CategoryToggle(

                      value: selectedCategory,

                      onChanged: (c) => setState(() => selectedCategory = c),

                    ),

                    const SizedBox(height: 20),

                    _AmountField(

                      label: 'Current stock',

                      controller: _stockCtrl,

                      unit: _selectedUnit,

                      units: _units,

                      onUnitChanged: (u) => setState(() => _selectedUnit = u),

                    ),

                    const SizedBox(height: 20),

                    _AmountField(

                      label: 'Reorder Threshold',

                      controller: _reorderCtrl,

                      unit: reorderUnit,

                      units: _units,

                      onUnitChanged: (u) => setState(() => reorderUnit = u),

                    ),

                    const SizedBox(height: 28),

                    Row(

                      mainAxisAlignment: MainAxisAlignment.spaceBetween,

                      children: [

                        TextButton.icon(

                          onPressed: _delete,

                          icon: const Icon(Icons.delete_outline, color: BenzColors.dangerText),

                          label: const Text(

                            'Delete',

                            style: TextStyle(color: BenzColors.dangerText, fontSize: 16),

                          ),

                        ),

                        ElevatedButton(

                          onPressed: _save,

                          style: ElevatedButton.styleFrom(

                            backgroundColor: BenzColors.primaryBrown,

                            shape: const StadiumBorder(),

                            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),

                          ),

                          child: const Text('SAVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),

                        ),

                      ],

                    ),

                  ],

                ),

              ),

            ],

          ),

        ),

      ),

    );

  }

}
