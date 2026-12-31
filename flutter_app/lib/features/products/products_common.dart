import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';

final productProvider = FutureProvider.autoDispose.family<Product, int>(
  (ref, id) => ref.watch(catalogRepositoryProvider).product(id),
);

const kindLabels = {
  'goods': 'Goods',
  'service': 'Service',
  'subscription': 'Subscription',
};

const intervalLabels = {
  'monthly': 'Monthly',
  'yearly': 'Yearly',
  'one_time': 'One-time',
};

const defaultUnits = {
  'goods': 'unit',
  'service': 'job',
  'subscription': 'seat',
};

/// The kinds a role may add or change, as `products.py` enforces.
List<String> writableKinds(AppRole? role) => switch (role) {
  AppRole.purchase || AppRole.md || AppRole.admin => productKinds,
  AppRole.sales || AppRole.manager => const ['service', 'subscription'],
  _ => const [],
};
