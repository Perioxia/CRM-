import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Changes when the signed-in user or the active team does. The API clients watch
/// it, so every provider that watches a client or repository reloads.
final dataScopeProvider = NotifierProvider<DataScope, int>(DataScope.new);

class DataScope extends Notifier<int> {
  @override
  int build() => 0;

  void reset() => state++;
}
