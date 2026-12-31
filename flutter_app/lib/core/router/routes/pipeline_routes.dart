import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/accounts/presentation/account_detail_screen.dart';
import 'package:perioxia_crm/features/accounts/presentation/accounts_screen.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_detail_screen.dart';
import 'package:perioxia_crm/features/deals/presentation/deals_screen.dart';
import 'package:perioxia_crm/features/forecast/presentation/forecast_screen.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_detail_screen.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_wizard_screen.dart';
import 'package:perioxia_crm/features/quotes/presentation/quotes_screen.dart';

int? _query(GoRouterState state, String name) =>
    int.tryParse(state.uri.queryParameters[name] ?? '');

List<RouteBase> get pipelineRoutes => [
  GoRoute(
    path: '/deals',
    builder: (_, _) => const DealsScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => DealDetailScreen(dealId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/accounts',
    builder: (_, _) => const AccountsScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => AccountDetailScreen(accountId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/quotes',
    builder: (_, state) => QuotesScreen(
      dealId: _query(state, 'deal_id'),
      clientId: _query(state, 'client_id'),
    ),
    routes: [
      GoRoute(
        path: 'new',
        builder: (_, state) => QuoteWizardScreen(
          dealId: _query(state, 'deal_id'),
          clientId: _query(state, 'client_id'),
        ),
      ),
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => QuoteDetailScreen(quoteId: id)),
      ),
    ],
  ),
  GoRoute(path: '/forecast', builder: (_, _) => const ForecastScreen()),
];
