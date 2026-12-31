import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/forecast.dart';
import 'package:perioxia_crm/data/repositories/forecast_repository.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';

typedef Period = ({int year, int month});

final forecastProvider = FutureProvider.autoDispose
    .family<List<ForecastRow>, Period>((ref, period) {
      ref.refreshOnPipelineWrite();
      return ref
          .watch(forecastRepositoryProvider)
          .report(period.year, period.month);
    });
