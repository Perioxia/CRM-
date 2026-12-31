import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

const _bands = {'': 'All bands', 'high': 'High', 'med': 'Medium', 'low': 'Low'};

class PredictionsScreen extends ConsumerStatefulWidget {
  const PredictionsScreen({super.key});

  @override
  ConsumerState<PredictionsScreen> createState() => _PredictionsScreenState();
}

class _PredictionsScreenState extends ConsumerState<PredictionsScreen> {
  Map<String, Map<String, num>> _weights = const {};
  String _band = '';

  Future<void> _train(WriteRunner run) async {
    var trained = false;
    var samples = 0;
    await run(
      () async {
        final result = await ref.read(settingsRepositoryProvider).trainModel();
        trained = result.trained;
        samples = result.samples;
        if (mounted) setState(() => _weights = result.weights);
      },
      onSuccess: () {
        showNote(
          context,
          context.t(
            trained
                ? 'Trained on {count} closed deals'
                : 'Not enough closed deals yet (have {count}); using base rate',
            {'count': samples},
          ),
        );
        ref.invalidate(predictionsProvider);
      },
    );
  }

  Color _tone(String band) => switch (band) {
    'high' => context.desk.error,
    'med' => context.desk.warning,
    _ => context.desk.textMuted,
  };

  @override
  Widget build(BuildContext context) => LoadedScreen<Predictions>(
    title: 'Predictive AI',
    provider: predictionsProvider,
    children: (context, predictions) {
      final model = predictions.model;
      final churn = [
        for (final client in predictions.churn)
          if (_band.isEmpty || client.band == _band) client,
      ];
      return [
        Text(
          context.t(
            'A deal win-probability model learned from your closed deals, and churn risk from invoice history.',
          ),
        ),
        SectionTitle(context.t('Deal win-probability model')),
        if (model == null)
          Muted(
            context.t(
              'No model yet — tap Train now once you have closed deals.',
            ),
          )
        else ...[
          Text(
            context.t(
              model.trained ? 'Trained' : 'Baseline (needs ≥10 closed deals with both wins and losses)',
            ),
          ),
          Muted(
            context.t('{count} closed deals · base win rate {rate}%', {
              'count': model.samples,
              'rate': (model.baseRate * 100).round(),
            }),
          ),
        ],
        const SizedBox(height: 8),
        WriteBuilder(
          builder: (context, run) => FilledButton.icon(
            style: tallButton,
            onPressed: run == null ? null : () => _train(run),
            icon: const Icon(Icons.refresh),
            label: Text(context.t('Train now')),
          ),
        ),
        if (_weights.isNotEmpty) ...[
          SectionTitle(context.t('Learned win-rates')),
          for (final feature in _weights.entries)
            AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    feature.key,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  for (final value in feature.value.entries)
                    Muted('${value.key}: ${(value.value * 100).round()}%'),
                ],
              ),
            ),
        ],
        SectionTitle(
          context.t('At-risk clients ({count})', {'count': churn.length}),
        ),
        Picker<String>(
          label: 'Band',
          value: _band,
          options: _bands,
          onChanged: (value) => setState(() => _band = value),
        ),
        const SizedBox(height: 8),
        if (churn.isEmpty)
          Muted(context.t('No clients with invoice history yet.')),
        for (final client in churn)
          AdminCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(client.name),
                      Muted(
                        context.t('{days}d since last invoice', {
                          'days': client.days,
                        }),
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  label: _bands[client.band] ?? client.band,
                  color: _tone(client.band),
                ),
              ],
            ),
          ),
      ];
    },
  );
}
