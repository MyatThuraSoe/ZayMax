import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/sales_entities.dart';

class HeldCartLine {
  const HeldCartLine({
    required this.variantId,
    required this.productName,
    required this.sku,
    required this.unitSymbol,
    required this.quantityOnHand,
    required this.quantity,
    required this.unitPriceMinor,
    this.variantName,
    this.barcode,
    this.productId,
    this.categoryId,
    this.baseUnitPriceMinor,
  });

  final String variantId;
  final String? productId;
  final String? categoryId;
  final String productName;
  final String? variantName;
  final String sku;
  final String? barcode;
  final String unitSymbol;
  final int quantityOnHand;
  final int quantity;
  final int unitPriceMinor;
  final int? baseUnitPriceMinor;

  Map<String, Object?> toJson() => {
        'variant_id': variantId,
        'product_id': productId,
        'category_id': categoryId,
        'product_name': productName,
        'variant_name': variantName,
        'sku': sku,
        'barcode': barcode,
        'unit_symbol': unitSymbol,
        'quantity_on_hand': quantityOnHand,
        'quantity': quantity,
        'unit_price_minor': unitPriceMinor,
        'base_unit_price_minor': baseUnitPriceMinor,
      };

  factory HeldCartLine.fromJson(Map<String, dynamic> json) => HeldCartLine(
        variantId: json['variant_id'] as String,
        productId: json['product_id'] as String?,
        categoryId: json['category_id'] as String?,
        productName: json['product_name'] as String,
        variantName: json['variant_name'] as String?,
        sku: json['sku'] as String,
        barcode: json['barcode'] as String?,
        unitSymbol: json['unit_symbol'] as String,
        quantityOnHand: json['quantity_on_hand'] as int? ?? 0,
        quantity: json['quantity'] as int,
        unitPriceMinor: json['unit_price_minor'] as int,
        baseUnitPriceMinor: json['base_unit_price_minor'] as int?,
      );
}

class HeldPosCart {
  const HeldPosCart({
    required this.id,
    required this.label,
    required this.createdAt,
    required this.checkoutKey,
    required this.lines,
    this.customer,
    this.discount,
    this.note,
    this.priceListId,
  });

  final String id;
  final String label;
  final DateTime createdAt;
  final String checkoutKey;
  final List<HeldCartLine> lines;
  final CustomerSummary? customer;
  final SaleDiscountDraft? discount;
  final String? note;
  final String? priceListId;

  int get totalMinor => lines.fold(
        0,
        (sum, line) => sum + line.quantity * line.unitPriceMinor,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'label': label,
        'created_at': createdAt.toIso8601String(),
        'checkout_key': checkoutKey,
        'lines': lines.map((line) => line.toJson()).toList(),
        'customer': customer == null
            ? null
            : {
                'id': customer!.id,
                'name': customer!.name,
                'phone': customer!.phone,
                'balance_minor': customer!.balanceMinor,
                'credit_limit_minor': customer!.creditLimitMinor,
              },
        'discount': discount == null
            ? null
            : {
                'type': discount!.type.code,
                'value': discount!.value,
                'reason': discount!.reason,
              },
        'note': note,
        'price_list_id': priceListId,
      };

  factory HeldPosCart.fromJson(Map<String, dynamic> json) {
    final customerJson = json['customer'] as Map<String, dynamic>?;
    final discountJson = json['discount'] as Map<String, dynamic>?;
    final discountType = discountJson?['type'] as String?;
    SaleDiscountType? discountTypeValue;
    for (final type in SaleDiscountType.values) {
      if (type.code == discountType) discountTypeValue = type;
    }
    if (discountJson != null && discountTypeValue == null) {
      throw const FormatException('Unknown discount type in held cart.');
    }
    return HeldPosCart(
      id: json['id'] as String,
      label: json['label'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      checkoutKey: json['checkout_key'] as String,
      lines: [
        for (final line in json['lines'] as List<dynamic>)
          HeldCartLine.fromJson(line as Map<String, dynamic>),
      ],
      customer: customerJson == null
          ? null
          : CustomerSummary(
              id: customerJson['id'] as String,
              name: customerJson['name'] as String,
              phone: customerJson['phone'] as String?,
              balanceMinor: customerJson['balance_minor'] as int? ?? 0,
              creditLimitMinor: customerJson['credit_limit_minor'] as int? ?? 0,
            ),
      discount: discountJson == null
          ? null
          : SaleDiscountDraft(
              type: discountTypeValue!,
              value: discountJson['value'] as int,
              reason: discountJson['reason'] as String?,
            ),
      note: json['note'] as String?,
      priceListId: json['price_list_id'] as String?,
    );
  }
}

class HeldCartStore {
  const HeldCartStore();

  Future<List<HeldPosCart>> load(String scope) async {
    final preferences = await SharedPreferences.getInstance();
    final serialized = preferences.getString(_key(scope));
    if (serialized == null) return const [];
    final decoded = jsonDecode(serialized) as List<dynamic>;
    return [
      for (final entry in decoded)
        HeldPosCart.fromJson(entry as Map<String, dynamic>),
    ];
  }

  Future<void> save(String scope, List<HeldPosCart> carts) async {
    final preferences = await SharedPreferences.getInstance();
    final success = await preferences.setString(
      _key(scope),
      jsonEncode(carts.map((cart) => cart.toJson()).toList()),
    );
    if (!success) throw StateError('Could not persist held carts.');
  }

  String _key(String scope) => 'held_pos_carts:$scope';
}
