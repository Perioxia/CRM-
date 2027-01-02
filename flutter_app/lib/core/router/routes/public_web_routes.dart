import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/features/public/manage_booking_screen.dart';
import 'package:perioxia_crm/features/public/public_document_screen.dart';
import 'package:perioxia_crm/features/public/public_form_screen.dart';
import 'package:perioxia_crm/features/public/public_info_screens.dart';
import 'package:perioxia_crm/features/public/public_repository.dart';

GoRoute _form(String path, PublicFormKind kind) => GoRoute(
  path: '$path/:slug',
  builder: (_, state) =>
      PublicFormScreen(kind: kind, slug: state.pathParameters['slug']!),
);

/// Outside the signed-in shell: customers open these from a link.
List<RouteBase> get publicWebRoutes => [
  _form('/f', PublicFormKind.lead),
  _form('/w', PublicFormKind.widget),
  _form('/c', PublicFormKind.support),
  GoRoute(
    path: '/book/manage/:key',
    builder: (_, state) =>
        ManageBookingScreen(bookingKey: state.pathParameters['key']!),
  ),
  _form('/book', PublicFormKind.booking),
  GoRoute(
    path: '/p/quote/:token',
    builder: (_, state) => PublicDocumentScreen(
      token: state.pathParameters['token']!,
      quote: true,
    ),
  ),
  GoRoute(
    path: '/p/invoice/:token',
    builder: (_, state) => PublicDocumentScreen(
      token: state.pathParameters['token']!,
      quote: false,
    ),
  ),
  GoRoute(
    path: '/p/pay/:token',
    builder: (_, state) =>
        TestPaymentScreen(token: state.pathParameters['token']!),
  ),
  GoRoute(path: '/privacy', builder: (_, _) => const PrivacyPolicyScreen()),
  GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
];
