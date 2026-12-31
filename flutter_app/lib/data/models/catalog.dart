import 'package:perioxia_crm/data/models/catalog_json.dart';

const productKinds = ['goods', 'service', 'subscription'];
const billingIntervals = ['monthly', 'yearly', 'one_time'];

class Product {
  Product.fromJson(Map<String, dynamic> json)
    : id = jsonField<int>(json, 'id'),
      name = jsonField<String>(json, 'name'),
      sku = jsonField<String?>(json, 'sku'),
      kind = jsonField<String>(json, 'kind'),
      billingInterval = jsonField<String?>(json, 'billing_interval'),
      unit = jsonField<String?>(json, 'unit'),
      unitPrice = jsonField<num>(json, 'unit_price'),
      taxRate = jsonField<num>(json, 'tax_rate'),
      hsn = jsonField<String?>(json, 'hsn'),
      stockItemId = jsonField<int?>(json, 'stock_item_id'),
      stockQuantity = jsonField<num?>(json, 'stock_quantity'),
      isActive = jsonField<bool>(json, 'is_active');

  final int id;
  final String name;
  final String? sku;
  final String kind;
  final String? billingInterval;
  final String? unit;
  final num unitPrice;
  final num taxRate;
  final String? hsn;
  final int? stockItemId;
  final num? stockQuantity;
  final bool isActive;
}

class StockItem {
  StockItem.fromJson(Map<String, dynamic> json)
    : id = jsonField<int>(json, 'id'),
      name = jsonField<String>(json, 'name'),
      sku = jsonField<String?>(json, 'sku'),
      category = jsonField<String?>(json, 'category'),
      unit = jsonField<String?>(json, 'unit'),
      unitPrice = jsonField<num>(json, 'unit_price'),
      quantity = jsonField<int>(json, 'quantity'),
      reorderLevel = jsonField<int>(json, 'reorder_level'),
      isLowStock = jsonField<bool>(json, 'is_low_stock');

  final int id;
  final String name;
  final String? sku;
  final String? category;
  final String? unit;
  final num unitPrice;
  final int quantity;
  final int reorderLevel;
  final bool isLowStock;
}

class PriceBook {
  PriceBook.fromJson(Map<String, dynamic> json)
    : id = jsonField<int>(json, 'id'),
      name = jsonField<String>(json, 'name'),
      isDefault = jsonField<bool>(json, 'is_default');

  final int id;
  final String name;
  final bool isDefault;
}

class ClientOption {
  const ClientOption({required this.id, required this.name, this.company});

  ClientOption.fromJson(Map<String, dynamic> json)
    : id = jsonField<int>(json, 'id'),
      name = jsonField<String>(json, 'name'),
      company = jsonField<String?>(json, 'company');

  final int id;
  final String name;
  final String? company;
}
