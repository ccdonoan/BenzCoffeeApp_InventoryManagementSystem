import 'dart:convert';
import 'dart:math' as math;
import 'package:image_picker/image_picker.dart'; // add `image_picker` to pubspec.yaml
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mock_repository.dart';

// ───────────────────────── Shared helpers ─────────────────────────

const _kBorder = Color(0xFFECE5E2);
const _kTint = Color(0xFFF3E8E6);
const _kPanel = Color(0xFFFBF7F4);
const _kGreen = Color(0xFF2EB82E);
const _kBtnRadius = 12.0; // same corner radius as the Production "Edit Order" pop-up buttons
const _kCardBtnRadius = 10.0; // recipe card VIEW button (matches Production "Add to Order")

/// Solid dark button, identical to "Save Changes" in Production's Edit Order pop-up.
ButtonStyle _primaryBtnStyle({Size minimumSize = const Size(0, 46), EdgeInsetsGeometry? padding}) => ElevatedButton.styleFrom(
      minimumSize: minimumSize,
      padding: padding,
      backgroundColor: BenzColors.darkEspresso,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kBtnRadius)),
    );

/// Outlined button, identical to "Cancel" in Production's Edit Order pop-up.
ButtonStyle _secondaryBtnStyle({Size minimumSize = const Size(0, 46)}) => OutlinedButton.styleFrom(
      minimumSize: minimumSize,
      foregroundColor: BenzColors.darkEspresso,
      side: const BorderSide(color: BenzColors.primaryBrown),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kBtnRadius)),
    );

/// Buttons styled like the Inventory screen's "Add Item" pop-up.
ButtonStyle _invPrimaryStyle({EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 28, vertical: 16)}) => ElevatedButton.styleFrom(
      backgroundColor: BenzColors.primaryBrown,
      foregroundColor: Colors.white,
      shape: const StadiumBorder(),
      padding: padding,
    );

ButtonStyle _invSecondaryStyle() => OutlinedButton.styleFrom(
      foregroundColor: BenzColors.darkEspresso,
      side: const BorderSide(color: BenzColors.darkEspresso),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
    );

/// Subcategory tag: same look as the tags on the Production page cards.
Widget _categoryTag(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: BenzColors.primaryBrown.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
    );

// Units a recipe may use for an ingredient, based on the unit it is stocked in.
// (kg <-> g and L <-> mL convert; pieces can only stay pieces.)
List<String> _unitOptions(String stockUnit) {
  if (stockUnit == 'kg' || stockUnit == 'g') return ['kg', 'g'];
  if (stockUnit == 'L' || stockUnit == 'mL') return ['L', 'mL'];
  return [stockUnit];
}

String _stockUnit(String ingredientId) {
  final l = MockDataHub.instance.getIngredients().where((i) => i.id == ingredientId);
  return l.isEmpty ? '' : l.first.unit;
}
const _kShadow = [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3))];

String _ingName(String id) {
  final l = MockDataHub.instance.getIngredients().where((i) => i.id == id);
  return l.isEmpty ? 'Unknown ingredient' : l.first.name;
}

String _fmt(num q) => q == q.roundToDouble() ? q.toInt().toString() : q.toString();

List<String> _words(String name) =>
    name.toLowerCase().split(RegExp(r'[^a-z]+')).where((w) => w.isNotEmpty).toList();

bool _hasWord(String name, Set<String> keys) => _words(name).any((w) =>
    keys.contains(w) || (w.endsWith('s') && keys.contains(w.substring(0, w.length - 1))));

/// "Item" = non-consumable materials (cup, spoon, ice, straw...).
/// Swap for a model field (e.g. ingredient.type) if you have one.
bool _isItemName(String name) => _hasWord(name, {
      'cup', 'spoon', 'ice', 'straw', 'lid', 'sleeve', 'napkin', 'bag', 'box',
      'container', 'bottle', 'tray', 'fork', 'stirrer', 'packaging', 'tissue', 'glove',
    });

IconData _iconFor(String name) {
  if (_isItemName(name)) {
    if (_hasWord(name, {'ice'})) return Icons.ac_unit;
    if (_hasWord(name, {'cup', 'bottle'})) return Icons.local_cafe_outlined;
    if (_hasWord(name, {'spoon', 'fork', 'stirrer'})) return Icons.restaurant_menu;
    return Icons.inventory_2_outlined;
  }
  if (_hasWord(name, {'coffee', 'espresso', 'bean'})) return Icons.coffee_outlined;
  if (_hasWord(name, {'milk', 'cream', 'yogurt'})) return Icons.local_drink_outlined;
  if (_hasWord(name, {'syrup', 'sauce', 'honey', 'water', 'juice', 'puree'})) return Icons.water_drop_outlined;
  if (_hasWord(name, {'sugar', 'flour', 'powder', 'cocoa', 'salt', 'matcha'})) return Icons.grain;
  if (_hasWord(name, {'egg'})) return Icons.egg_outlined;
  if (_hasWord(name, {'butter', 'cheese', 'bread', 'cake', 'dough'})) return Icons.bakery_dining_outlined;
  if (_hasWord(name, {'strawberry', 'fruit', 'berry', 'lemon', 'mango', 'banana', 'mint', 'leaf', 'tea'})) return Icons.eco_outlined;
  return Icons.restaurant_outlined;
}

Widget _recipeImage(String url, {double? width, double? height, double iconSize = 52, Color? fallbackBg, Color? fallbackIconColor}) {
  Widget fallback() => SizedBox(
        width: width,
        height: height,
        child: ColoredBox(color: fallbackBg ?? _kTint, child: Center(child: Icon(Icons.local_cafe, size: iconSize, color: fallbackIconColor ?? BenzColors.primaryBrown))),
      );
  if (url.isEmpty) return fallback();
  if (url.startsWith('data:')) {
    try {
      return Image.memory(base64Decode(url.split(',').last), width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback());
    } catch (_) {
      return fallback();
    }
  }
  return Image.network(url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      loadingBuilder: (c, child, p) => p == null ? child : SizedBox(width: width, height: height, child: const ColoredBox(color: _kTint, child: Center(child: CircularProgressIndicator()))),
      errorBuilder: (_, __, ___) => fallback());
}

/// Small rounded icon button (edit / archive / delete) with clear padding.
Widget _miniBtn(IconData icon, String tip, VoidCallback onTap, {required Color bg, required Color border, required Color fg}) => Tooltip(
      message: tip,
      child: Material(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8), child: Icon(icon, size: 17, color: fg)),
        ),
      ),
    );

Widget _editBtn(VoidCallback f) => _miniBtn(Icons.edit_outlined, 'Edit', f, bg: const Color(0xFFFCEDEA), border: const Color(0xFFE0B8B0), fg: const Color(0xFF8A5A50));
Widget _archiveBtn(bool archived, VoidCallback f) => _miniBtn(archived ? Icons.unarchive_outlined : Icons.archive_outlined, archived ? 'Unarchive' : 'Archive', f, bg: const Color(0xFFFFF3D9), border: const Color(0xFFF0C770), fg: const Color(0xFFC98A00));
Widget _deleteBtn(VoidCallback f) => _miniBtn(Icons.delete_outline, 'Delete', f, bg: const Color(0xFFFFC9C9), border: const Color(0xFFF2A0A0), fg: const Color(0xFFD32F2F));

Widget _pill(String text, {Color? bg, Color? fg, Color? border, double size = 10}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg ?? Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: border ?? Colors.grey.shade400)),
      child: Text(text, style: TextStyle(fontSize: size, color: fg ?? Colors.grey.shade800, fontWeight: FontWeight.w500)),
    );

Widget _statusBadge(bool archived) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      decoration: BoxDecoration(color: archived ? Colors.deepOrange : _kGreen, borderRadius: BorderRadius.circular(20)),
      child: Text(archived ? 'ARCHIVED' : 'ACTIVE', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
    );




/// Plain white header used by the Add/Edit Recipe pop-up (same look as Production's "Edit Order").
Widget _editorHeader(BuildContext context, String title, String subtitle) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          color: BenzColors.paleBeige,
          padding: const EdgeInsets.fromLTRB(28, 18, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso))),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: BenzColors.darkEspresso)),
            ]),
            Text(subtitle, style: const TextStyle(fontSize: 15, color: BenzColors.darkEspresso)),
          ]),
        ),
        const Divider(height: 1, color: Color(0xFFE8DDD8)),
      ],
    );

/// Editable quantity box used in the Add/Edit Recipe ingredient list.
class _QtyField extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  const _QtyField({super.key, required this.value, required this.onChanged});
  @override
  State<_QtyField> createState() => _QtyFieldState();
}

class _QtyFieldState extends State<_QtyField> {
  late final TextEditingController _ctrl = TextEditingController(text: _fmt(widget.value));
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Leaving the box with an empty/invalid value restores the last valid quantity.
    _focus.addListener(() {
      if (!_focus.hasFocus) {
        final n = double.tryParse(_ctrl.text.trim());
        if (n == null || n <= 0) _ctrl.text = _fmt(widget.value);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _QtyField old) {
    super.didUpdateWidget(old);
    // Value changed from outside (e.g. the same item was added again): show it.
    final typed = double.tryParse(_ctrl.text.trim());
    if (typed != widget.value) _ctrl.text = _fmt(widget.value);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 38,
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            isDense: true,
            hintText: '1',
            hintStyle: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.normal),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFD8CBC6))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFD8CBC6))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: BenzColors.primaryBrown, width: 1.5)),
          ),
          onChanged: (t) {
            final n = double.tryParse(t.trim());
            if (n != null && n > 0) widget.onChanged(n);
          },
        ),
      );
}

// ── Ingredient / item table shared by Details and Editor ──

Widget _partHeader({bool action = false}) {
  const s = TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54);
  return Padding(
    padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
    child: Row(children: [
      const Expanded(child: Text('Ingredient', style: s)),
      const SizedBox(width: 80, child: Text('Quantity', textAlign: TextAlign.center, style: s)),
      SizedBox(width: action ? 72 : 70, child: const Text('Unit', textAlign: TextAlign.center, style: s)),
      if (action) const SizedBox(width: 36),
    ]),
  );
}

Widget _partRow(RecipeItemIngredient p, {VoidCallback? onRemove, ValueChanged<double>? onQtyChanged, ValueChanged<String>? onUnitChanged}) {
  final n = _ingName(p.ingredientId);
  final editing = onRemove != null;
  final options = _unitOptions(_stockUnit(p.ingredientId));
  if (!options.contains(p.unit)) options.add(p.unit);
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: const BoxDecoration(border: Border(top: BorderSide(color: _kBorder))),
    child: Row(children: [
      Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: _kTint, borderRadius: BorderRadius.circular(8)),
        child: Icon(_iconFor(n), size: 18, color: BenzColors.primaryBrown),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(n, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
      if (editing)
        SizedBox(width: 80, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _QtyField(key: ValueKey('qty-${p.ingredientId}'), value: p.quantity, onChanged: (v) => onQtyChanged?.call(v))))
      else
        SizedBox(width: 80, child: Text(_fmt(p.quantity), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold))),
      if (editing && options.length > 1)
        SizedBox(
          width: 72,
          child: Center(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: p.unit,
                isDense: true,
                borderRadius: BorderRadius.circular(8),
                style: const TextStyle(fontSize: 13, color: BenzColors.darkEspresso, fontWeight: FontWeight.w600),
                items: options.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                onChanged: (u) {
                  if (u != null) onUnitChanged?.call(u);
                },
              ),
            ),
          ),
        )
      else
        SizedBox(width: editing ? 72 : 70, child: Text(p.unit, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Colors.grey.shade700))),
      if (editing)
        SizedBox(
          width: 36,
          child: Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 28,
              height: 28,
              child: IconButton(
                onPressed: onRemove,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Colors.redAccent),
              ),
            ),
          ),
        ),
    ]),
  );
}

Widget _partsPanel(List<RecipeItemIngredient> parts, {void Function(RecipeItemIngredient)? onRemove, void Function(RecipeItemIngredient, double)? onQtyChanged, void Function(RecipeItemIngredient, String)? onUnitChanged, VoidCallback? onAddIngredient, VoidCallback? onAddItem}) {
  final editing = onRemove != null;
  final ings = parts.where((p) => !_isItemName(_ingName(p.ingredientId))).toList();
  final items = parts.where((p) => _isItemName(_ingName(p.ingredientId))).toList();

  Widget section(String title, IconData icon, List<RecipeItemIngredient> list, VoidCallback? onAdd, String addLabel, bool filled) {
    if (!editing && list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: BenzColors.primaryBrown),
          const SizedBox(width: 8),
          Expanded(child: Text('$title (${list.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          if (onAdd != null)
            ElevatedButton.icon(
              style: _invPrimaryStyle(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 16),
              label: Text(addLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
        ]),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('None added yet.', style: TextStyle(color: Colors.grey.shade600)))
        else ...[
          _partHeader(action: editing),
          ...list.map((p) => _partRow(p, onRemove: editing ? () => onRemove(p) : null, onQtyChanged: editing && onQtyChanged != null ? (v) => onQtyChanged(p, v) : null, onUnitChanged: editing && onUnitChanged != null ? (u) => onUnitChanged(p, u) : null)),
        ],
      ]),
    );
  }

  return Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: editing ? Colors.white : _kPanel, borderRadius: BorderRadius.circular(16), border: Border.all(color: editing ? const Color(0xFFE8DDD8) : _kBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      section('Ingredients', Icons.science_outlined, ings, onAddIngredient, 'Add Ingredient', true),
      section('Items', Icons.inventory_2_outlined, items, onAddItem, 'Add Item', true),
    ]),
  );
}

// ───────────────────────── Screen ─────────────────────────

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});
  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  bool _grid = true, _archived = false;
  String _query = '', _category = 'All', _sub = 'All';

  void _edit([Recipe? recipe]) => showDialog(context: context, builder: (_) => _RecipeEditor(recipe: recipe));

  Widget _infoCell(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ]);

  void _details(Recipe r) => showDialog(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980, maxHeight: 780),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _editorHeader(ctx, 'Item Details', 'See the full details of your recipe.'),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: LayoutBuilder(builder: (context, box) {
                    final left = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(children: [
                          _recipeImage(r.imageUrl, width: double.infinity, height: 220, iconSize: 60, fallbackBg: BenzColors.paleBeige, fallbackIconColor: BenzColors.darkEspresso),
                          Positioned(left: 12, top: 12, child: _categoryTag(r.subcategory)),
                          Positioned(right: 12, bottom: 12, child: _pill('${r.yieldAmount} ${r.yieldUnit}', size: 11)),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      // Recipe name sits BELOW the image
                      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        Expanded(child: Text(r.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.1))),
                        const SizedBox(width: 10),
                        _statusBadge(r.isArchived),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        Text('₱${r.price.toStringAsFixed(2)}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: BenzColors.primaryBrown)),
                        const Spacer(),
                        Text('${r.ingredients.length} ingredients', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                      ]),
                      if (r.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(r.description, style: TextStyle(fontSize: 14, height: 1.4, color: Colors.grey.shade800)),
                      ],
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: _kPanel, borderRadius: BorderRadius.circular(12), border: Border.all(color: _kBorder)),
                        child: Wrap(spacing: 28, runSpacing: 12, children: [
                          _infoCell('Category', r.category),
                          _infoCell('Subcategory', r.subcategory),
                          _infoCell('Yield per batch', '${r.yieldAmount}'),
                          _infoCell('Yield unit', r.yieldUnit),
                        ]),
                      ),
                    ]);
                    final right = _partsPanel(r.ingredients);
                    if (box.maxWidth < 700) {
                      return Column(children: [left, const SizedBox(height: 16), right]);
                    }
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 5, child: left),
                      const SizedBox(width: 24),
                      Expanded(flex: 6, child: right),
                    ]);
                  }),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
                decoration: const BoxDecoration(color: BenzColors.paleBeige, border: Border(top: BorderSide(color: Color(0xFFE8DDD8)))),
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  OutlinedButton(
                    style: _secondaryBtnStyle(minimumSize: const Size(160, 46)),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    style: _primaryBtnStyle(minimumSize: const Size(160, 46)),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _edit(r);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );

  Future<void> _delete(Recipe r) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('Delete recipe?'),
              content: Text('Delete ${r.name}? This cannot be undone in the current session.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
              ],
            ));
    if (yes == true) MockDataHub.instance.deleteRecipe(r.id);
  }

  // ── header ──
  Widget _header() => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('RECIPES', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
            const SizedBox(height: 4),
            Text('View, customize, and add a recipe.', style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
          ]),
        ),
        Material(
          color: BenzColors.primaryBrown,
          elevation: 5,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => _edit(),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 30, vertical: 18),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add, color: Colors.white),
                SizedBox(width: 12),
                Text('ADD RECIPE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 0.5)),
              ]),
            ),
          ),
        ),
      ]);

  // ── nav bar (copied from reference) ──
  Widget _catTab(String label, IconData icon) {
    final on = _category == label;
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: () => setState(() {
        _category = label;
        _sub = 'All';
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(color: on ? BenzColors.primaryBrown : Colors.transparent, borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: on ? Colors.white : Colors.black87),
          const SizedBox(width: 6),
          Text(label.toUpperCase(), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: on ? Colors.white : Colors.black87)),
        ]),
      ),
    );
  }

  Widget _viewBtn(IconData icon, bool on, VoidCallback f, {required bool left}) => InkWell(
        onTap: f,
        child: Container(
          width: 56,
          height: 40,
          decoration: BoxDecoration(
            color: on ? BenzColors.primaryBrown : Colors.white,
            borderRadius: BorderRadius.horizontal(left: Radius.circular(left ? 20 : 0), right: Radius.circular(left ? 0 : 20)),
          ),
          child: Icon(icon, color: on ? Colors.white : Colors.black87),
        ),
      );

  Widget _navBar() => LayoutBuilder(builder: (context, box) {
        final searchW = math.max(220.0, box.maxWidth - 640);
        return Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), boxShadow: _kShadow),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _catTab('All', Icons.menu_book_outlined),
              _catTab('Drink', Icons.local_cafe_outlined),
              _catTab('Food', Icons.restaurant),
            ]),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Checkbox(value: _archived, onChanged: (v) => setState(() => _archived = v ?? false)),
            const Text('Show archived', style: TextStyle(fontSize: 12)),
          ]),
          SizedBox(
            width: searchW,
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search recipes...',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: Colors.grey.shade500)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: Colors.grey.shade500)),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: _kShadow),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _viewBtn(Icons.grid_view, _grid, () => setState(() => _grid = true), left: true),
                _viewBtn(Icons.menu, !_grid, () => setState(() => _grid = false), left: false),
              ]),
            ),
          ),
        ]);
      });

  Widget _subChips(List<String> subs) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: subs.map((s) {
            final on = _sub == s;
            return Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => setState(() => _sub = s),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                  decoration: BoxDecoration(color: on ? BenzColors.primaryBrown : Colors.white, borderRadius: BorderRadius.circular(30), boxShadow: on ? null : _kShadow),
                  child: Text(s, style: TextStyle(fontSize: 13, color: on ? Colors.white : Colors.black87)),
                ),
              ),
            );
          }).toList(),
        ),
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: MockDataHub.instance,
      builder: (context, _) {
        final all = MockDataHub.instance.getRecipes().where((r) => _category == 'All' || r.category == _category).toList();
        final subs = ['All', ...{...all.map((r) => r.subcategory)}];
        if (!subs.contains(_sub)) _sub = 'All';
        final q = _query.toLowerCase();
        final data = all
            .where((r) =>
                r.isArchived == _archived && // checked = ONLY archived recipes
                (_sub == 'All' || r.subcategory == _sub) &&
                (r.name.toLowerCase().contains(q) || r.subcategory.toLowerCase().contains(q)))
            .toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header(),
          const SizedBox(height: 24),
          _navBar(),
          const SizedBox(height: 14),
          _subChips(subs),
          const SizedBox(height: 14),
          Expanded(
            child: data.isEmpty
                ? Center(child: Text(_archived ? 'No archived recipes.' : 'No recipes match your filters.'))
                : SingleChildScrollView(
                    child: _grid ? Wrap(spacing: 16, runSpacing: 16, children: data.map(_recipeCard).toList()) : _table(data),
                  ),
          ),
        ]);
      });

  // ── grid card ──
  Widget _recipeCard(Recipe r) => Container(
        width: 248,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: _kShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(children: [
              _recipeImage(r.imageUrl, width: double.infinity, height: 172),
              Positioned(left: 8, top: 8, child: _categoryTag(r.subcategory)),
            ]),
          ),
          const SizedBox(height: 12),
          // Name gets the full row width (up to 2 lines); status dot sits beside it.
          Row(children: [
            Expanded(child: Text(r.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
            const SizedBox(width: 6),
            Container(width: 9, height: 9, decoration: BoxDecoration(color: r.isArchived ? Colors.deepOrange : const Color(0xFF1B7F1B), shape: BoxShape.circle)),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Text('₱${r.price.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Text('${r.ingredients.length} ing.', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            const Spacer(),
            _pill('${r.yieldAmount} ${r.yieldUnit}', size: 9),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: BenzColors.primaryBrown, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kCardBtnRadius)), padding: const EdgeInsets.symmetric(vertical: 12)),
                onPressed: () => _details(r),
                child: const Text('VIEW', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
              ),
            ),
            const SizedBox(width: 6),
            _editBtn(() => _edit(r)),
            const SizedBox(width: 4),
            _archiveBtn(r.isArchived, () => MockDataHub.instance.toggleArchiveRecipe(r.id)),
            const SizedBox(width: 4),
            _deleteBtn(() => _delete(r)),
          ]),
        ]),
      );

  // ── list view = table ──
  Widget _table(List<Recipe> data) {
    const h = TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF6F4033));
    Widget head() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: const BoxDecoration(color: _kTint),
          child: const Row(children: [
            Expanded(flex: 5, child: Text('Product', style: h)),
            Expanded(flex: 2, child: Text('Category', style: h)),
            Expanded(flex: 2, child: Text('Yield per Batch', style: h)),
            Expanded(flex: 2, child: Text('Price', style: h)),
            Expanded(flex: 2, child: Text('Status', style: h)),
            SizedBox(width: 230, child: Text('Actions', textAlign: TextAlign.center, style: h)),
          ]),
        );
    Widget row(Recipe r) => InkWell(
          onTap: () => _details(r),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFB9A39D)))),
            child: Row(children: [
              Expanded(
                flex: 5,
                child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: _recipeImage(r.imageUrl, width: 64, height: 56, iconSize: 26)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        r.ingredients.isEmpty ? 'No ingredients' : r.ingredients.take(3).map((p) => _ingName(p.ingredientId)).join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: BenzColors.primaryBrown),
                      ),
                    ]),
                  ),
                ]),
              ),
              Expanded(flex: 2, child: Text(r.subcategory, style: TextStyle(fontSize: 12.5, color: BenzColors.primaryBrown))),
              Expanded(flex: 2, child: Text('${r.yieldAmount} ${r.yieldUnit}', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800))),
              Expanded(flex: 2, child: Text('₱${r.price.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
              Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: _statusBadge(r.isArchived))),
              SizedBox(
                width: 230,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kCardBtnRadius)), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), foregroundColor: BenzColors.primaryBrown, side: const BorderSide(color: Color(0xFFE0B8B0)), backgroundColor: const Color(0xFFFCEDEA)),
                    onPressed: () => _details(r),
                    child: const Text('View', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 6),
                  _editBtn(() => _edit(r)),
                  const SizedBox(width: 4),
                  _archiveBtn(r.isArchived, () => MockDataHub.instance.toggleArchiveRecipe(r.id)),
                  const SizedBox(width: 4),
                  _deleteBtn(() => _delete(r)),
                ]),
              ),
            ]),
          ),
        );

    return LayoutBuilder(builder: (context, box) {
      final w = math.max(box.maxWidth, 900.0);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          width: w,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFB9A39D))),
          child: Column(children: [head(), ...data.map(row)]),
        ),
      );
    });
  }
}

// ───────────────────────── Editor ─────────────────────────

class _RecipeEditor extends StatefulWidget {
  final Recipe? recipe;
  const _RecipeEditor({this.recipe});
  @override
  State<_RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<_RecipeEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController name, price, description, yieldAmount;
  late String category, subcategory, yieldUnit, image;
  late List<RecipeItemIngredient> parts;

  @override
  void initState() {
    super.initState();
    final r = widget.recipe;
    name = TextEditingController(text: r?.name ?? '');
    price = TextEditingController(text: r?.price.toString() ?? '');
    description = TextEditingController(text: r?.description ?? '');
    yieldAmount = TextEditingController(text: r?.yieldAmount.toString() ?? '');
    image = r?.imageUrl ?? '';
    category = r?.category ?? 'Drink';
    subcategory = r?.subcategory ?? '';
    yieldUnit = r?.yieldUnit ?? '';
    parts = List.of(r?.ingredients ?? []);
  }

  @override
  void dispose() {
    for (final c in [name, price, description, yieldAmount]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => v == null || v.trim().isEmpty ? 'Required' : null;
  String? _positive(String? v) {
    final n = double.tryParse(v ?? '');
    return n == null || n <= 0 ? 'Enter a number greater than 0' : null;
  }

  InputDecoration _dec([String? hint]) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c));
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.normal),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: b(_kBorder),
      enabledBorder: b(const Color(0xFFD8CBC6)),
      focusedBorder: b(BenzColors.primaryBrown),
    );
  }

  Widget _labeled(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: BenzColors.primaryBrown),
            children: [
              TextSpan(text: label.endsWith('*') ? label.substring(0, label.length - 1) : label),
              if (label.endsWith('*')) const TextSpan(text: '*', style: TextStyle(color: Colors.red, fontWeight: FontWeight.normal)),
            ],
          )),
          const SizedBox(height: 6),
          child,
        ]),
      );

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    var ext = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : 'png';
    if (ext == 'jpg') ext = 'jpeg';
    if (!mounted) return;
    setState(() => image = 'data:image/$ext;base64,${base64Encode(bytes)}');
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (parts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one ingredient or item.')));
      return;
    }
    final r = Recipe(
      id: widget.recipe?.id ?? 'rec-${DateTime.now().microsecondsSinceEpoch}',
      name: name.text.trim(),
      category: category,
      subcategory: subcategory.trim(),
      price: double.parse(price.text),
      yieldAmount: int.parse(yieldAmount.text),
      yieldUnit: yieldUnit,
      description: description.text.trim(),
      isArchived: widget.recipe?.isArchived ?? false,
      imageUrl: image,
      ingredients: parts,
    );
    if (widget.recipe == null) {
      MockDataHub.instance.addRecipe(r);
    } else {
      MockDataHub.instance.updateRecipe(r);
    }
    Navigator.pop(context);
  }

  Future<void> _add({required bool item}) async {
    final available = MockDataHub.instance.getIngredients().where((i) => _isItemName(i.name) == item).toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(item ? 'No items available.' : 'No ingredients available.')));
      return;
    }
    String id = available.first.id;
    String unit = available.first.unit;
    final quantity = TextEditingController();
    final result = await showDialog<RecipeItemIngredient>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  title: Text(item ? 'Add item' : 'Add ingredient', style: const TextStyle(fontWeight: FontWeight.bold, color: BenzColors.darkEspresso)),
                  content: SizedBox(
                    width: 420,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          initialValue: id,
                          isExpanded: true,
                          items: available.map((i) => DropdownMenuItem(value: i.id, child: Text(i.name))).toList(),
                          onChanged: (v) => update(() {
                                id = v!;
                                unit = available.firstWhere((i) => i.id == id).unit;
                              })),
                      const SizedBox(height: 12),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Expanded(
                          child: TextField(
                            controller: quantity,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(labelText: 'Quantity', hintText: 'e.g. 1', hintStyle: TextStyle(color: Colors.grey.shade600)),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 110,
                          child: DropdownButtonFormField<String>(
                            key: ValueKey('unit-$id'),
                            initialValue: unit,
                            decoration: const InputDecoration(labelText: 'Unit'),
                            items: _unitOptions(available.firstWhere((i) => i.id == id).unit).map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                            onChanged: (u) => update(() => unit = u!),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  actions: [
                    OutlinedButton(style: _invSecondaryStyle(), onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL', style: TextStyle(fontWeight: FontWeight.bold))),
                    ElevatedButton(
                        style: _invPrimaryStyle(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16)),
                        onPressed: () {
                          final n = quantity.text.trim().isEmpty ? 1.0 : double.tryParse(quantity.text.trim());
                          if (n == null || n <= 0) return;
                          Navigator.pop(ctx, RecipeItemIngredient(ingredientId: id, quantity: n, unit: unit));
                        },
                        child: const Text('ADD', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                  ],
                )));
    quantity.dispose();
    if (result == null) return;
    setState(() {
      // Same ingredient/item already in the recipe? Add to its quantity instead of a new row.
      final i = parts.indexWhere((p) => p.ingredientId == result.ingredientId);
      if (i == -1) {
        parts.add(result);
      } else {
        final existing = parts[i];
        final add = convertUnit(result.quantity, result.unit, existing.unit) ?? result.quantity;
        parts[i] = RecipeItemIngredient(ingredientId: existing.ingredientId, quantity: existing.quantity + add, unit: existing.unit);
      }
    });
  }

  /// Typed quantity from the row's text box.
  void _setQty(RecipeItemIngredient p, double q) {
    final i = parts.indexOf(p);
    if (i == -1) return;
    setState(() => parts[i] = RecipeItemIngredient(ingredientId: p.ingredientId, quantity: q, unit: p.unit));
  }

  /// Unit picked from the row's dropdown (the typed number is kept as is).
  void _setUnit(RecipeItemIngredient p, String unit) {
    final i = parts.indexOf(p);
    if (i == -1) return;
    setState(() => parts[i] = RecipeItemIngredient(ingredientId: p.ingredientId, quantity: p.quantity, unit: unit));
  }

  Widget _formColumn() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _labeled('Recipe Name*', TextFormField(controller: name, validator: _required, decoration: _dec('e.g. Strawberry Frappe'))),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _labeled(
                'Category*',
                DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: _dec(),
                    items: ['Drink', 'Food'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setState(() => category = v!))),
          ),
          const SizedBox(width: 14),
          Expanded(child: _labeled('Subcategory*', TextFormField(initialValue: subcategory, validator: _required, decoration: _dec('e.g. Iced Coffee'), onChanged: (v) => subcategory = v))),
        ]),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _labeled(
                'Yield per Batch*',
                TextFormField(
                    controller: yieldAmount,
                    keyboardType: TextInputType.number,
                    decoration: _dec('e.g. 1'),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n <= 0 ? 'Enter a positive whole number' : null;
                    })),
          ),
          const SizedBox(width: 14),
          Expanded(child: _labeled('Yield Unit*', TextFormField(initialValue: yieldUnit, validator: _required, decoration: _dec('e.g. cup/batch'), onChanged: (v) => yieldUnit = v))),
        ]),
        _labeled('Price (₱)*', TextFormField(controller: price, validator: _positive, keyboardType: TextInputType.number, decoration: _dec('120.00'))),
        // Description has a visible, bordered writing area
        _labeled('Description*', TextFormField(controller: description, validator: _required, minLines: 4, maxLines: 6, decoration: _dec('e.g. Creamy blended strawberry drink topped with whipped cream'))),
        _labeled(
          'Image',
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: _recipeImage(image, width: 110, height: 90, iconSize: 32)),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              style: _invPrimaryStyle(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14)),
              onPressed: _pickImage,
              icon: const Icon(Icons.upload_outlined, size: 18),
              label: Text(image.isEmpty ? 'Upload image' : 'Change image'),
            ),
            if (image.isNotEmpty) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  onPressed: () => setState(() => image = ''),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Remove image',
                  icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Colors.redAccent),
                ),
              ),
            ],
          ]),
        ),
      ]);

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 800),
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _editorHeader(context, widget.recipe == null ? 'Add Recipe' : 'Edit Recipe', widget.recipe == null ? 'Add a new recipe.' : 'Edit your recipe.'),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: LayoutBuilder(builder: (context, box) {
                    final panel = _partsPanel(
                      parts,
                      onRemove: (p) => setState(() => parts.remove(p)),
                      onQtyChanged: _setQty,
                      onUnitChanged: _setUnit,
                      onAddIngredient: () => _add(item: false),
                      onAddItem: () => _add(item: true),
                    );
                    if (box.maxWidth < 720) return Column(children: [_formColumn(), const SizedBox(height: 8), panel]);
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 5, child: _formColumn()),
                      const SizedBox(width: 24),
                      Expanded(flex: 5, child: panel),
                    ]);
                  }),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
                decoration: const BoxDecoration(color: BenzColors.paleBeige, border: Border(top: BorderSide(color: Color(0xFFE8DDD8)))),
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  OutlinedButton(
                    style: _secondaryBtnStyle(minimumSize: const Size(160, 46)),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    style: _primaryBtnStyle(minimumSize: const Size(160, 46)),
                    onPressed: _save,
                    child: Text(widget.recipe == null ? 'Save Recipe' : 'Save Changes'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
}