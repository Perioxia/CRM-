import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/module_repository.dart';

/// The active modules everyone in the company sees.
final customModulesProvider = FutureProvider.autoDispose<List<CustomModule>>(
  (ref) => ref.watch(moduleRepositoryProvider).modules(),
);

/// Every module, for the screen that defines them.
final allModulesProvider = FutureProvider.autoDispose<List<CustomModule>>(
  (ref) => ref.watch(moduleRepositoryProvider).modules(all: true),
);

final moduleFieldsProvider = FutureProvider.autoDispose
    .family<List<FieldDef>, int>(
      (ref, id) => ref.watch(moduleRepositoryProvider).fields(id),
    );

typedef ModuleRecords = ({
  CustomModule module,
  List<FieldDef> fields,
  List<ModuleRecord> records,
});

final moduleRecordsProvider = FutureProvider.autoDispose
    .family<ModuleRecords, String>((ref, slug) async {
      final repo = ref.watch(moduleRepositoryProvider);
      final module = (await repo.modules())
          .where((m) => m.slug == slug)
          .firstOrNull;
      if (module == null) {
        throw const ApiException(statusCode: 404, message: 'Module not found.');
      }
      final fields = await repo.fields(module.id);
      return (
        module: module,
        fields: [
          for (final field in fields)
            if (field.isActive) field,
        ],
        records: await repo.records(module.id),
      );
    });
