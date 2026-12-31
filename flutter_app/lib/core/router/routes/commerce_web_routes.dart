import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/products/presentation/price_book_screen.dart';
import 'package:perioxia_crm/features/products/presentation/price_books_screen.dart';
import 'package:perioxia_crm/features/quotes/presentation/approval_settings_screen.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_plans_screen.dart';

List<RouteBase> get commerceWebRoutes => [
  GoRoute(
    path: '/price-books',
    builder: (_, _) => const PriceBooksScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => PriceBookScreen(bookId: id)),
      ),
    ],
  ),
  GoRoute(path: '/quote-plans', builder: (_, _) => const QuotePlansScreen()),
  GoRoute(
    path: '/approval-settings',
    builder: (_, _) => const ApprovalSettingsScreen(),
  ),
];
