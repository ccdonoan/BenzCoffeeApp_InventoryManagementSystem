import 'dart:convert';

import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../api/inventory_api.dart';
import '../api/recipe_api.dart';
import '../api/production_api.dart';
import '../api/dashboard_api.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../api/audit_api.dart';

class MockDataHub extends ChangeNotifier {
  static String get _baseUrl => '${ApiConfig.baseUrl}/api/ingredients/';
  static String get _reportsUrl => '${ApiConfig.baseUrl}/api/reports/';
  static final MockDataHub instance = MockDataHub._internal();
 
  MockDataHub._internal() {
    _initializeSeedData();
  }
  
  Future<void> reloadAll() async {
    await Future.wait([
      loadIngredients(), 
      loadRecipes(), 
      loadDashboard(),
      loadAuditLogs(),]);
    await Future.wait([loadIngredients(), loadRecipes(), loadProductionHistory(), loadDashboard()]);
  }

  final List<Ingredient> _ingredients = [];
  Map<String, dynamic> _reports = {};
  bool _reportsLoading = false;
  String? _reportsError;
  
Map<String, dynamic> getReports() => _reports;

bool get reportsLoading => _reportsLoading;

String? get reportsError => _reportsError;

Future<void> loadReports({int days = 30}) async {
  _reportsLoading = true;
  _reportsError = null;
  notifyListeners();

  try {
    final uri = Uri.parse(_reportsUrl).replace(
      queryParameters: {'days': days.toString()},
    );

    final response = await ApiClient.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to load reports: ${response.statusCode} ${response.body}',
      );
    }

    _reports = jsonDecode(response.body) as Map<String, dynamic>;
  } catch (e) {
    _reportsError = e.toString();
    debugPrint('Error loading reports: $e');
  } finally {
    _reportsLoading = false;
    notifyListeners();
  }
}

  final List<Recipe> _recipes = [];
  final List<ProductionRecord> _productionHistory = [];
  final List<AuditLogEntry> _auditLogs = [];
  final AppSettings _settings = AppSettings();
  

  void _initializeSeedData() {

    _recipes.addAll([
      Recipe(
        id: 'rec-1', name: 'Strawberry Frappe', category: 'Drink', subcategory: 'Frappe', price: 120.0, yieldAmount: 1, yieldUnit: 'cup/batch',
        description: 'A cold, blended creamy drink made with strawberries, milk, ice, and puree topped with whipped cream.',
        imageUrl: 'https://images.unsplash.com/photo-1572490122747-3968b75cc699?w=400',
        ingredients: [
          RecipeItemIngredient(ingredientId: 'ing-4', quantity: 0.25, unit: 'L'),
          RecipeItemIngredient(ingredientId: 'ing-10', quantity: 0.10, unit: 'L'),
          RecipeItemIngredient(ingredientId: 'ing-3', quantity: 0.05, unit: 'kg'),
        ],
      ),
      Recipe(
        id: 'rec-2', name: 'Iced Americano', category: 'Drink', subcategory: 'Iced Coffee', price: 120.0, yieldAmount: 1, yieldUnit: 'cup/batch',
        description: 'Bold espresso poured over cold filtered water and ice.',
        imageUrl: 'https://images.unsplash.com/photo-1517701604599-bb29b565090c?w=400',
        ingredients: [RecipeItemIngredient(ingredientId: 'ing-1', quantity: 0.02, unit: 'kg')],
      ),
      Recipe(
        id: 'rec-3', name: 'Red Velvet Cake', category: 'Food', subcategory: 'Pastries', price: 120.0, yieldAmount: 1, yieldUnit: 'slice/batch',
        description: 'Rich cocoa layered with velvety cream cheese frosting.',
        imageUrl: 'https://images.unsplash.com/photo-1586788680434-30d324b2d46f?w=400',
        ingredients: [
          RecipeItemIngredient(ingredientId: 'ing-5', quantity: 0.15, unit: 'kg'),
          RecipeItemIngredient(ingredientId: 'ing-6', quantity: 0.05, unit: 'kg'),
          RecipeItemIngredient(ingredientId: 'ing-7', quantity: 1, unit: 'Pcs'),
        ],
      ),
      Recipe(
        id: 'rec-4', name: 'Tiger Milk Tea', category: 'Drink', subcategory: 'Milk Tea', price: 120.0, yieldAmount: 1, yieldUnit: 'cup/batch',
        description: 'Rich brown sugar stripes with fresh milk and boba.',
        imageUrl: 'https://images.unsplash.com/photo-1558857563-b37cf5a73e44?w=400',
        ingredients: [
          RecipeItemIngredient(ingredientId: 'ing-4', quantity: 0.3, unit: 'L'),
          RecipeItemIngredient(ingredientId: 'ing-3', quantity: 0.04, unit: 'kg'),
        ],
      ),
    ]);
  }

  List<Ingredient> getIngredients() => List.unmodifiable(_ingredients);
  List<Recipe> getRecipes() => List.unmodifiable(_recipes);
  List<ProductionRecord> getHistory() => List.unmodifiable(_productionHistory);
  List<AuditLogEntry> getLogs() => List.unmodifiable(_auditLogs);

  Future<void> loadAuditLogs() async {
  try {
    final logs = await AuditApi.fetchAll();

    _auditLogs
      ..clear()
      ..addAll(logs);

    notifyListeners();
  } catch (e) {
    debugPrint('Error loading audit logs: $e');
  }
}
  AppSettings getSettings() => _settings;

  
Future<void> addIngredient(Ingredient ingredient) async {
  try {
    final response = await ApiClient.post(
      Uri.parse(_baseUrl),
      body: jsonEncode({
        'ingredient': ingredient.name,
        'stock': ingredient.currentStock,
        'unit': ingredient.unit,
        'threshold': ingredient.reorderThreshold,
        'threshold_unit': ingredient.reorderUnit,
        'category': ingredient.category,
      }),
    );

    if (response.statusCode != 201) {
      throw Exception(
        'Failed to add ingredient: ${response.statusCode} ${response.body}',
      );
    }

    final savedIngredient = Ingredient.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );

    _ingredients.add(savedIngredient);

    _log(
      AuditCategory.inventory,
      "Ingredient added",
      savedIngredient.name,
      "+${savedIngredient.currentStock} ${savedIngredient.unit}",
      DeltaType.positive,
    );

    notifyListeners();
  } catch (e) {
    debugPrint('Error adding ingredient: $e');
    rethrow;
  }
}

Future<void> updateIngredient(Ingredient ingredient) async {
  try {
    final response = await ApiClient.patch(
      Uri.parse('$_baseUrl${ingredient.id}/'),
      body: jsonEncode({
        'ingredient': ingredient.name,
        'stock': ingredient.currentStock,
        'unit': ingredient.unit,
        'threshold': ingredient.reorderThreshold,
        'threshold_unit': ingredient.reorderUnit,
        'category': ingredient.category,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to update ingredient: ${response.statusCode} ${response.body}',
      );
    }

    final updatedIngredient = Ingredient.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );

    final idx = _ingredients.indexWhere((i) => i.id == ingredient.id);

    if (idx != -1) {
      _ingredients[idx] = updatedIngredient;

      _log(
        AuditCategory.inventory,
        "Ingredient updated",
        updatedIngredient.name,
        "Stock: ${updatedIngredient.currentStock} ${updatedIngredient.unit}",
        DeltaType.neutral,
      );

      notifyListeners();
    }
  } catch (e) {
    debugPrint('Error updating ingredient: $e');
    rethrow;
  }
}

Future<void> deleteIngredient(String id) async {
  try {
    final found = _ingredients.where((i) => i.id == id).toList();

    if (found.isEmpty) return;

    if (_recipes.any(
      (r) => r.ingredients.any((part) => part.ingredientId == id),
    )) {
      return;
    }

    final response = await ApiClient.delete(
      Uri.parse('$_baseUrl$id/'),
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Failed to delete ingredient: ${response.statusCode} ${response.body}',
      );
    }

    _ingredients.removeWhere((i) => i.id == id);

    _log(
      AuditCategory.inventory,
      "Ingredient deleted",
      found.first.name,
      "Removed",
      DeltaType.negative,
    );

    notifyListeners();
  } catch (e) {
    debugPrint('Error deleting ingredient: $e');
    rethrow;
  }
}


  Future<void> loadDashboard() async {
    dashboardLoading = true;
    dashboardError = null;
    notifyListeners();

    try {
      _dashboardData = await DashboardApi.fetchDashboardData();
    } catch (e) {
      dashboardError = e.toString();
      debugPrint('Error loading dashboard: $e');
    } finally {
      dashboardLoading = false;
      notifyListeners();
    }
  }


  Future<void> addRecipe(Recipe recipe) async {
    final saved = await RecipeApi.create(recipe); // sends to Django
    _recipes.add(saved);
    _recipes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _log(AuditCategory.recipe, "Recipe added", saved.name, "Created", DeltaType.positive);
    notifyListeners();
  }

  Future<void> updateRecipe(Recipe recipe) async {
    final saved = await RecipeApi.update(recipe); // calls Django
    final idx = _recipes.indexWhere((r) => r.id == saved.id);
    if (idx != -1) {
      _recipes[idx] = saved;
      _recipes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _log(AuditCategory.recipe, "Recipe updated", saved.name, "Edited", DeltaType.neutral);
      notifyListeners();
    }
  }

  Future<void> toggleArchiveRecipe(String id) async {
    final current = _recipes.firstWhere((r) => r.id == id);
    final saved = await RecipeApi.setArchived(id, !current.isArchived);
    final idx = _recipes.indexWhere((r) => r.id == id);
    if (idx != -1) {
      _recipes[idx] = saved;
      _log(AuditCategory.recipe, "Recipe archived", saved.name,
          saved.isArchived ? "Archived" : "Restored", DeltaType.neutral);
      notifyListeners();
    }
  }

  Future<void> deleteRecipe(String id) async {
    final found = _recipes.where((r) => r.id == id).toList();
    if (found.isEmpty) return;
    
    await RecipeApi.delete(id);
    _recipes.removeWhere((r) => r.id == id);
    _log(AuditCategory.recipe, "Recipe deleted", found.first.name, "Removed", DeltaType.negative);
    notifyListeners();
  }

  Map<String, dynamic>? _dashboardData;
  Map<String, dynamic>? get dashboardData => _dashboardData;
  bool dashboardLoading = false;
  String? dashboardError;
  String? loadError;

  Future<void> loadIngredients() async {
    try {
      final items = await InventoryApi.fetchAll();
      _ingredients..clear()..addAll(items);
      loadError = null;
    } catch (e) {
      loadError = e.toString();
    }
    notifyListeners();
  }

  String? productionHistoryError;
  bool productionLoading = false;

  Future<void> loadProductionHistory() async {
    productionLoading = true;
    notifyListeners();
    try {
      final fresh = await ProductionApi.fetchAll();
      _productionHistory
        ..clear()
        ..addAll(fresh);
      productionHistoryError = null;
    } catch (e) {
      productionHistoryError = e.toString();
    }
    productionLoading = false;
    notifyListeners();
  }


  Future<void> loadRecipes() async {
    try {
      final items = await RecipeApi.fetchAll();
      _recipes..clear()..addAll(items);
      loadError = null;
    } catch (e) {
      loadError = e.toString();
    }
    notifyListeners();
  }

  /// Checks the whole order before modifying stock. Returns a user-readable error.
  String? productionError(List<OrderCartItem> items) {
    if (items.isEmpty) return 'Add a product to the order.';
    final needs = <String, double>{};
    for (final item in items) {
      if (item.quantity <= 0 || item.recipe.isArchived) return 'Invalid or archived recipe in order.';
      for (final part in item.recipe.ingredients) {
        final ingredient = _ingredients.where((i) => i.id == part.ingredientId).toList();
        if (ingredient.isEmpty) return 'An ingredient is missing from inventory.';
        // The recipe may use a different unit (e.g. g) than the stock (e.g. kg): convert first.
        final qty = convertUnit(part.quantity, part.unit, ingredient.first.unit);
        if (qty == null) return 'Unit mismatch for ${ingredient.first.name}: ${part.unit} vs ${ingredient.first.unit}.';
        needs.update(part.ingredientId, (v) => v + qty * item.quantity, ifAbsent: () => qty * item.quantity);
      }
    }
    for (final entry in needs.entries) {
      final ingredient = _ingredients.firstWhere((i) => i.id == entry.key);
      if (ingredient.currentStock < entry.value) return 'Insufficient ${ingredient.name}: need ${entry.value} ${ingredient.unit}, available ${ingredient.currentStock}.';
    }
    return null;
  }

  Future<String> executeProduction(List<OrderCartItem> items, bool allowOverride) async {
    if (items.isEmpty) throw StateError('Add a product to the order.');

    final payload = items
        .map((item) => {
              'recipe_name': item.recipe.name,
              'quantity': item.quantity,
            })
        .toList();

    final result = await ProductionApi.confirmOrder(payload);
    _productionHistory.insertAll(0, result.records);

    for (final rec in result.records) {
      _log(
        AuditCategory.production,
        'Production confirmed',
        rec.recipeName,
        '-${rec.quantity} produced',
        DeltaType.negative,
      );
    }

    // Sync local inventory stock with Django's atomic deduct_stock()
    await loadIngredients();
    notifyListeners();
    return result.referenceId;
  }

  /// Edits a production log. Only allowed within [ProductionRecord.editWindow]
  /// of the log's date, with a positive quantity and a non-empty comment.
  /// Returns false (and changes nothing) otherwise.
  Future<bool> updateProductionRecord(String id, int newQuantity, String comment) async {
    final idx = _productionHistory.indexWhere((r) => r.id == id);
    if (idx == -1) return false;
    final record = _productionHistory[idx];
    final note = comment.trim();
    if (!record.isEditable || newQuantity <= 0 || note.isEmpty) return false;

    final oldQuantity = record.quantity;
    final updated = await ProductionApi.updateRecord(
      id: id,
      newQuantity: newQuantity,
      comment: note,
    );

    _productionHistory[idx] = updated;
    _log(
      AuditCategory.production,
      'Production log edited',
      '${updated.recipeName}: $note',
      '$oldQuantity -> ${updated.quantity} units',
      DeltaType.neutral,
    );

    // Sync local inventory stock in case Django adjusted quantities on edit
    await loadIngredients();
    notifyListeners();
    return true;
  }


  void updateSettings() {
    _log(AuditCategory.settings, 'Settings updated', _settings.cafeName, 'Saved', DeltaType.neutral);
    notifyListeners();
  }

  void _log(
  AuditCategory category,
  String title,
  String subtitle,
  String change,
  DeltaType delta,
) {
  loadAuditLogs();
}
}