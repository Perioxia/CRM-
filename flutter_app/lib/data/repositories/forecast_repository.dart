import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/forecast.dart';

const _forecasting = '/api/forecasting';

final forecastRepositoryProvider = Provider<ForecastRepository>(
  (ref) => ForecastRepository(ref.watch(apiClientProvider)),
);

class ForecastRepository {
  ForecastRepository(this._api);

  final ApiClient _api;

  Future<List<ForecastRow>> report(int year, int month) async {
    final response = await _api.get<Map<String, dynamic>>(
      '$_forecasting/report',
      queryParameters: {'year': year, 'month': month},
    );
    return [
      for (final row in response.data!['items'] as List)
        ForecastRow.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<void> setQuota({
    required int userId,
    required int year,
    required int month,
    required String amount,
  }) => _api.put<dynamic>(
    '$_forecasting/quotas',
    data: {'user_id': userId, 'year': year, 'month': month, 'amount': amount},
  );
}
