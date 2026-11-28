enum StockStatus { inStock, lowStock, outOfStock }

/// Category of an inventory item: consumable ingredient or physical material.
const List<String> kItemCategories = ['Ingredient', 'Material'];

/// Converts [value] from unit [from] to unit [to].
/// Returns null when the units are incompatible (e.g. kg -> L).
double? convertUnit(double value, String from, String to) {
  if (from == to) return value;
  const weight = {'kg': 1000.0, 'g': 1.0};
  const volume = {'L': 1000.0, 'mL': 1.0};
  for (final family in [weight, volume]) {
    if (family.containsKey(from) && family.containsKey(to)) {
      return value * family[from]! / family[to]!;
    }
  }
  return null;
}

class Ingredient {
  final String id;
  String name;
  double currentStock;
  double reorderThreshold;
  String unit;
  String reorderUnit; // unit of reorderThreshold (independent from [unit])
  String category; // 'Ingredient' or 'Material'
  List<double> history7Days;

  Ingredient({
    required this.id,
    required this.name,
    required this.currentStock,
    required this.reorderThreshold,
    required this.unit,
    String? reorderUnit,
    this.category = 'Ingredient',
    List<double>? history7Days,
  })  : reorderUnit = reorderUnit ?? unit,
        history7Days = history7Days ?? [currentStock, currentStock, currentStock, currentStock, currentStock];
          
    factory Ingredient.fromJson(Map<String, dynamic> json) {
      return Ingredient(
        id: json['ingredient_id'].toString(),
        name: json['ingredient'] ?? '',
        currentStock: (json['stock'] as num).toDouble(),
        reorderThreshold: (json['threshold'] as num).toDouble(),
        unit: json['unit'] ?? 'kg',
        reorderUnit: json['threshold_unit'] ?? json['unit'] ?? 'kg',
        category: json['category'] ?? 'Ingredient',
        history7Days: (json['history_7_days'] as List<dynamic>?)
          ?.map((value) => (value as num).toDouble())
          .toList(),
        );
  }

  /// Reorder threshold expressed in the stock unit.
  double get thresholdInStockUnit => convertUnit(reorderThreshold, reorderUnit, unit) ?? reorderThreshold;

  StockStatus get status {
    if (currentStock <= 0) return StockStatus.outOfStock;
    if (currentStock <= thresholdInStockUnit) return StockStatus.lowStock;
    return StockStatus.inStock;
  }
}

class RecipeItemIngredient {
  final String ingredientId;
  final double quantity;
  final String unit;

  RecipeItemIngredient({required this.ingredientId, required this.quantity, required this.unit});
  factory RecipeItemIngredient.fromJson(Map<String, dynamic> j) => RecipeItemIngredient(
        ingredientId: j['ingredientId'].toString(),
        quantity: (j['quantity'] as num).toDouble(),
        unit: j['unit'] as String,
      );
    }

class Recipe {
  final String id;
  String name;
  String category; // 'Drink' or 'Food'
  String subcategory; 
  double price;
  int yieldAmount;
  String yieldUnit;
  String description;
  bool isArchived;
  String imageUrl;
  List<RecipeItemIngredient> ingredients;

  Recipe({
    required this.id,
    required this.name,
    required this.category,
    required this.subcategory,
    required this.price,
    required this.yieldAmount,
    required this.yieldUnit,
    required this.description,
    this.isArchived = false,
    required this.imageUrl,
    required this.ingredients,
  });
    factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
        id: j['id'].toString(),
        name: j['name'] as String,
        category: j['category'] as String,
        subcategory: (j['subcategory'] ?? '') as String,
        price: (j['price'] as num).toDouble(),
        yieldAmount: (j['yieldAmount'] as num).toInt(),
        yieldUnit: j['yieldUnit'] as String,
        description: j['description'] as String,
        isArchived: (j['isArchived'] ?? false) as bool,
        imageUrl: (j['imageUrl'] ?? '') as String,
        ingredients: ((j['ingredients'] ?? []) as List)
            .map((e) => RecipeItemIngredient.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class OrderCartItem {
  final Recipe recipe;
  int quantity;

  OrderCartItem({required this.recipe, this.quantity = 1});
}

class ProductionRecord {
  final String id;
  final String recipeName;
  int quantity;
  final DateTime timestamp;

  /// Why the log was edited (required whenever a log is edited).
  String? comment;
  DateTime? editedAt;
  int? originalQuantity;

  /// Logs can only be edited within this window after they were produced.
  static const Duration editWindow = Duration(days: 7);

  ProductionRecord({
    required this.id,
    required this.recipeName,
    required this.quantity,
    required this.timestamp,
    this.comment,
    this.editedAt,
    this.originalQuantity,
  });

  factory ProductionRecord.fromJson(Map<String, dynamic> j) {
    return ProductionRecord(
      id: (j['id'] ?? j['record_id'] ?? j['reference_id']).toString(),
      recipeName: j['recipe_name'] as String,
      quantity: (j['quantity'] as num).toInt(),
      timestamp: DateTime.parse((j['timestamp'] ?? j['created_at']) as String).toLocal(),
      comment: j['comment'] as String?,
      editedAt: j['edited_at'] != null
          ? DateTime.parse(j['edited_at'] as String).toLocal()
          : null,
      originalQuantity: (j['original_quantity'] as num?)?.toInt(),
    );
  }

  bool get isEditable => DateTime.now().difference(timestamp) <= editWindow;
  bool get isEdited => editedAt != null;
}

enum AuditCategory { inventory, production, recipe, settings }
enum DeltaType { positive, negative, neutral }

class AuditLogEntry {
  final String id;
  final DateTime timestamp;
  final AuditCategory category;
  final String badgeText;
  final String title;
  final String subtitle;
  final String changeLabel;
  final DeltaType deltaType;

  AuditLogEntry({
    required this.id,
    required this.timestamp,
    required this.category,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.changeLabel,
    required this.deltaType,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> j) => AuditLogEntry(
        id: j['id'].toString(),
        timestamp: DateTime.parse(j['timestamp'] as String),
        category: AuditCategory.values.byName(j['category'] as String),
        badgeText: (j['badgeText'] ?? '').toString(),
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '') as String,
        changeLabel: (j['changeLabel'] ?? '') as String,
        deltaType: DeltaType.values.byName((j['deltaType'] ?? 'neutral') as String),
      );
}

class AppSettings {
  String cafeName;
  String passcode;
  String recoveryCode;
  bool autoArchiveOldRecipes;
  bool allowProductionOverride;
  String phone;
  String address;
  String email;

  AppSettings({
    this.cafeName = 'BENZ COFFEE',
    this.passcode = '1234', 
    this.recoveryCode = 'BENZ-9941',
    this.autoArchiveOldRecipes = true,
    this.allowProductionOverride = true,
    this.phone = '+63 912 345 6789',
    this.address = 'Brewspire Cafe, Tech Hub Ave',
    this.email = 'hello@benzcoffee.com',
  });
}