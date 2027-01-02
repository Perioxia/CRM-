import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';

/// A key the server always sends; its value may still be null.
T _key<T>(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key)) {
    throw FormatException('The response has no "$key"');
  }
  return json[key] as T;
}

enum PublicFormKind { lead, widget, support, booking }

/// What a public form says about itself.
class PublicFormInfo {
  const PublicFormInfo({
    this.headline,
    this.companyName,
    this.hostName,
    this.durationMinutes,
  });

  factory PublicFormInfo.fromJson(
    PublicFormKind kind,
    Map<String, dynamic> json,
  ) {
    final booking = kind == PublicFormKind.booking;
    return PublicFormInfo(
      headline: _key<String?>(json, 'headline'),
      companyName: _key<String?>(json, 'company_name'),
      hostName: booking ? (json['host_name'] as String?) ?? '' : null,
      durationMinutes: booking
          ? (json['duration_minutes'] as num?)?.toInt() ?? 60
          : null,
    );
  }

  final String? headline;
  final String? companyName;
  final String? hostName;
  final int? durationMinutes;
}

class PublicLine {
  const PublicLine({
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    this.hsn,
  });

  factory PublicLine.fromJson(Map<String, dynamic> json) => PublicLine(
    description: _key<String?>(json, 'description') ?? '',
    quantity: _key<num>(json, 'quantity'),
    unitPrice: _key<num>(json, 'unit_price'),
    total: _key<num>(json, 'total'),
    hsn: _key<String?>(json, 'hsn'),
  );

  final String description;
  final num quantity;
  final num unitPrice;
  final num total;
  final String? hsn;
}

/// A quote or an invoice as its customer sees it.
class PublicDocument {
  const PublicDocument({
    required this.number,
    this.title,
    this.companyName,
    this.clientName,
    required this.status,
    this.issuedDate,
    this.dueDate,
    required this.items,
    required this.subtotal,
    required this.tax,
    this.discount = 0,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.taxMode,
    required this.total,
    this.sellerGstin,
    this.buyerGstin,
    this.placeOfSupply,
    this.notes,
    this.canAccept = false,
    this.canReject = false,
    this.payable = false,
    this.testPayment = false,
  });

  factory PublicDocument.fromJson(
    Map<String, dynamic> json, {
    required bool quote,
  }) => PublicDocument(
    number: _key<String>(json, quote ? 'quote_number' : 'invoice_number'),
    title: quote ? _key<String?>(json, 'title') : null,
    companyName: _key<String?>(json, 'company_name'),
    clientName: _key<String?>(json, 'client_name'),
    status: _key<String>(json, 'status'),
    issuedDate: quote ? null : _key<String?>(json, 'issued_date'),
    dueDate: quote ? null : _key<String?>(json, 'due_date'),
    items: [
      for (final item in _key<List<dynamic>>(json, 'items'))
        PublicLine.fromJson(item as Map<String, dynamic>),
    ],
    subtotal: _key<num>(json, 'subtotal'),
    tax: _key<num>(json, 'tax'),
    discount: quote ? 0 : _key<num>(json, 'discount'),
    cgst: _key<num>(json, 'cgst'),
    sgst: _key<num>(json, 'sgst'),
    igst: _key<num>(json, 'igst'),
    taxMode: _key<String?>(json, 'tax_mode'),
    total: _key<num>(json, 'total'),
    sellerGstin: _key<String?>(json, 'seller_gstin'),
    buyerGstin: _key<String?>(json, 'buyer_gstin'),
    placeOfSupply: _key<String?>(json, 'place_of_supply'),
    notes: _key<String?>(json, 'notes'),
    canAccept: quote && _key<bool>(json, 'can_accept'),
    canReject: quote && _key<bool>(json, 'can_reject'),
    payable: !quote && _key<bool>(json, 'payable'),
    testPayment: !quote && _key<bool>(json, 'test_payment'),
  );

  final String number;
  final String? title;
  final String? companyName;
  final String? clientName;
  final String status;
  final String? issuedDate;
  final String? dueDate;
  final List<PublicLine> items;
  final num subtotal;
  final num tax;
  final num discount;
  final num cgst;
  final num sgst;
  final num igst;

  /// `intra`, `inter`, or null for a plain tax line.
  final String? taxMode;
  final num total;
  final String? sellerGstin;
  final String? buyerGstin;
  final String? placeOfSupply;
  final String? notes;
  final bool canAccept;
  final bool canReject;
  final bool payable;
  final bool testPayment;
}

/// The unauthenticated endpoints behind the customer pages. It sends no
/// sign-in, so a staff member sees exactly what the customer sees.
class PublicRepository {
  PublicRepository(this._dio);

  final Dio _dio;

  static String _formPath(PublicFormKind kind, String slug) {
    final part = switch (kind) {
      PublicFormKind.lead => 'forms',
      PublicFormKind.widget => 'widget',
      PublicFormKind.support => 'cases',
      PublicFormKind.booking => 'book',
    };
    return '/api/public/$part/${Uri.encodeComponent(slug)}';
  }

  Future<Map<String, dynamic>> _get(String path) async =>
      (await _dio.get<dynamic>(path)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> _post(String path, [Object? data]) async =>
      (await _dio.post<dynamic>(path, data: data)).data as Map<String, dynamic>;

  Future<PublicFormInfo> form(PublicFormKind kind, String slug) async =>
      PublicFormInfo.fromJson(kind, await _get(_formPath(kind, slug)));

  /// For a booking, answers the in-app path where the guest can change it.
  Future<String?> submit(
    PublicFormKind kind,
    String slug,
    Map<String, String> values,
  ) async {
    final path = _formPath(kind, slug);
    final reply = await _post(
      kind == PublicFormKind.widget ? path : '$path/submit',
      {
        ...values,
        // The trap field for form-filling robots; a person leaves it empty.
        'website': '',
      },
    );
    return reply['manage_path'] as String?;
  }

  static String _managed(String key) =>
      '/api/public/book/manage/${Uri.encodeComponent(key)}';

  Future<GuestBooking> booking(String key) async =>
      GuestBooking.fromJson(await _get(_managed(key)));

  Future<void> rescheduleBooking(String key, DateTime start) async {
    await _post('${_managed(key)}/reschedule', {
      'starts_at': start.toUtc().toIso8601String(),
    });
  }

  Future<void> cancelBooking(String key) async {
    await _post('${_managed(key)}/cancel');
  }

  static String _portal(bool quote, String token) =>
      '/api/portal/${quote ? 'quotes' : 'invoices'}/'
      '${Uri.encodeComponent(token)}';

  Future<PublicDocument> document(String token, {required bool quote}) async =>
      PublicDocument.fromJson(await _get(_portal(quote, token)), quote: quote);

  Future<void> answerQuote(String token, {required bool accept}) async {
    await _post('${_portal(true, token)}/${accept ? 'accept' : 'reject'}');
  }

  /// The page on which the invoice is paid.
  Future<String> paymentUrl(String token) async =>
      _key<String>(await _post('${_portal(false, token)}/pay'), 'payment_url');

  /// Refused where test payments are off.
  Future<void> checkTestPayment(String token) async {
    await _get('/api/portal/pay-stub/${Uri.encodeComponent(token)}');
  }

  /// The stand-in payment used while no payment provider is set up.
  Future<void> completeTestPayment(String token) async {
    await _post('/api/portal/pay-stub/${Uri.encodeComponent(token)}');
  }
}

class GuestBooking {
  const GuestBooking({
    required this.companyName,
    required this.hostName,
    required this.startsAt,
    required this.cancelled,
    required this.canChange,
  });

  factory GuestBooking.fromJson(Map<String, dynamic> json) => GuestBooking(
    companyName: _key<String>(json, 'company_name'),
    hostName: _key<String>(json, 'host_name'),
    startsAt: parseApiDate(_key<String>(json, 'starts_at')),
    cancelled: _key<String>(json, 'status') == 'cancelled',
    canChange: _key<bool>(json, 'can_change'),
  );

  final String companyName;
  final String hostName;
  final DateTime? startsAt;
  final bool cancelled;
  final bool canChange;
}

final guestBookingProvider = FutureProvider.autoDispose
    .family<GuestBooking, String>(
      (ref, key) => ref.watch(publicRepositoryProvider).booking(key),
    );

final publicRepositoryProvider = Provider<PublicRepository>(
  (ref) => PublicRepository(buildDio(ref.watch(httpAdapterProvider))),
);

final publicFormProvider = FutureProvider.autoDispose
    .family<PublicFormInfo, (PublicFormKind, String)>(
      (ref, key) => ref.watch(publicRepositoryProvider).form(key.$1, key.$2),
    );

final publicDocumentProvider = FutureProvider.autoDispose
    .family<PublicDocument, (bool quote, String token)>(
      (ref, key) =>
          ref.watch(publicRepositoryProvider).document(key.$2, quote: key.$1),
    );

final testPaymentProvider = FutureProvider.autoDispose.family<void, String>(
  (ref, token) => ref.watch(publicRepositoryProvider).checkTestPayment(token),
);

/// Whether the link itself is wrong, as opposed to the server being
/// unreachable.
bool isDeadLink(Object error) {
  final code = error is DioException ? error.response?.statusCode : null;
  return code == 404 || code == 410;
}

/// The web pages' wording for a refused submission.
String submitError(
  Object error, {
  required String invalid,
  required String tooMany,
  required String fallback,
}) {
  if (error is! DioException || error.response == null) {
    return errorMessage(error);
  }
  return switch (error.response!.statusCode) {
    429 => tooMany,
    400 => invalid,
    _ => error.response!.data is Map ? errorMessage(error) : fallback,
  };
}
