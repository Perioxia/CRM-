import 'package:perioxia_crm/data/models/catalog_json.dart';

const invoiceStatuses = ['Draft', 'Pending', 'Paid', 'Overdue', 'Cancelled'];

/// The purchase list sends lower-case statuses, everything else capitalised.
String _status(Map<String, dynamic> json) {
  final raw = jsonField<String>(json, 'status');
  return raw.isEmpty
      ? raw
      : '${raw[0].toUpperCase()}${raw.substring(1).toLowerCase()}';
}

/// One row of any invoice list. The endpoints name the same things differently.
class InvoiceRow {
  InvoiceRow({
    required this.id,
    required this.client,
    required this.amount,
    this.number,
    this.status,
    this.person,
    this.date,
    this.dueDate,
  });

  /// `items` of `/api/invoices` and `/api/manager/invoices`.
  factory InvoiceRow.fromSales(Map<String, dynamic> json) => InvoiceRow(
    id: jsonField<int>(json, 'id'),
    number: jsonField<String?>(json, 'invoice_number'),
    client: jsonField<String?>(json, 'client'),
    amount: jsonField<num>(json, 'total'),
    status: _status(json),
    person: jsonField<String?>(json, 'sales_rep_name'),
    date: jsonField<String?>(json, 'issued_date'),
    dueDate: jsonField<String?>(json, 'due_date'),
  );

  /// `invoices` of `/api/purchase/invoices`.
  factory InvoiceRow.fromPurchase(Map<String, dynamic> json) => InvoiceRow(
    id: jsonField<int>(json, 'id'),
    number: jsonField<String?>(json, 'number'),
    client: jsonField<String?>(json, 'client'),
    amount: jsonField<num?>(json, 'amount'),
    status: _status(json),
    person: jsonField<String?>(json, 'sales_rep_name'),
    date: jsonField<String?>(json, 'issued'),
    dueDate: jsonField<String?>(json, 'due'),
  );

  /// `sales` of `/api/purchase/sales`.
  factory InvoiceRow.fromSale(Map<String, dynamic> json) => InvoiceRow(
    id: jsonField<int>(json, 'id'),
    client: jsonField<String?>(json, 'client'),
    amount: jsonField<num>(json, 'amount'),
    status: _status(json),
    person: jsonField<String?>(json, 'salesperson'),
    date: jsonField<String?>(json, 'date'),
  );

  /// `approval_queue` of the purchase dashboard, which has no status.
  factory InvoiceRow.fromQueue(Map<String, dynamic> json) => InvoiceRow(
    id: jsonField<int>(json, 'id'),
    client: jsonField<String?>(json, 'client'),
    amount: jsonField<num>(json, 'amount'),
    person: jsonField<String?>(json, 'salesperson'),
    date: jsonField<String?>(json, 'date'),
  );

  final int id;
  final String? number;
  final String? client;
  final num? amount;
  final String? status;
  final String? person;
  final String? date;
  final String? dueDate;
}

class InvoiceLine {
  /// A line of an invoice detail.
  InvoiceLine.fromJson(Map<String, dynamic> json)
    : description = jsonField<String?>(json, 'description'),
      quantity = jsonField<num>(json, 'quantity'),
      total = jsonField<num>(json, 'total'),
      unitPrice = jsonField<num?>(json, 'unit_price'),
      hsn = jsonField<String?>(json, 'hsn'),
      // Only the sales endpoint sends a rate per line.
      taxRate = json['tax_rate'] as num?;

  /// A line of a purchase review, which has no price or HSN.
  InvoiceLine.fromSale(Map<String, dynamic> json)
    : description = jsonField<String?>(json, 'description'),
      quantity = jsonField<num>(json, 'quantity'),
      total = jsonField<num>(json, 'total'),
      unitPrice = _each(json),
      hsn = null,
      taxRate = null;

  /// The review endpoint sends no price, so it is the total over the quantity.
  static num? _each(Map<String, dynamic> json) {
    final quantity = jsonField<num>(json, 'quantity');
    return quantity == 0 ? null : jsonField<num>(json, 'total') / quantity;
  }

  final String? description;
  final num quantity;
  final num total;
  final num? unitPrice;
  final String? hsn;
  final num? taxRate;
}

/// `/api/invoices/{id}` and `/api/purchase/invoices/{id}`.
class InvoiceDoc {
  /// `/api/invoices/{id}`, which also carries the e-invoice fields.
  factory InvoiceDoc.fromSales(Map<String, dynamic> json) => InvoiceDoc._(
    json,
    irn: jsonField<String?>(json, 'irn'),
    irnTest: jsonField<bool>(json, 'irn_test'),
    einvoiceMode: jsonField<String?>(json, 'einvoice_mode'),
    ackNo: jsonField<Object?>(json, 'ack_no')?.toString(),
    ackDate: jsonField<String?>(json, 'ack_date'),
  );

  factory InvoiceDoc.fromPurchase(Map<String, dynamic> json) =>
      InvoiceDoc._(json);

  InvoiceDoc._(
    Map<String, dynamic> json, {
    this.irn,
    this.irnTest = false,
    this.einvoiceMode,
    this.ackNo,
    this.ackDate,
  }) : id = jsonField<int>(json, 'id'),
       number = jsonField<String?>(json, 'number'),
       status = _status(json),
       clientName = jsonField<String?>(jsonObject(json['client']), 'name'),
       clientEmail = jsonField<String?>(jsonObject(json['client']), 'email'),
       clientAddress = jsonField<String?>(
         jsonObject(json['client']),
         'address',
       ),
       lines = jsonList(json, 'items').map(InvoiceLine.fromJson).toList(),
       subtotal = jsonField<num>(json, 'subtotal'),
       tax = jsonField<num>(json, 'tax'),
       discount = jsonField<num>(json, 'discount'),
       cgst = jsonField<num?>(json, 'cgst'),
       sgst = jsonField<num?>(json, 'sgst'),
       igst = jsonField<num?>(json, 'igst'),
       total = jsonField<num>(json, 'total'),
       taxMode = jsonField<String?>(json, 'tax_mode'),
       sellerGstin = jsonField<String?>(json, 'seller_gstin'),
       buyerGstin = jsonField<String?>(json, 'buyer_gstin'),
       placeOfSupply = jsonField<String?>(json, 'place_of_supply'),
       issued = jsonField<String?>(json, 'issued'),
       due = jsonField<String?>(json, 'due'),
       paidAt = jsonField<String?>(json, 'paid_at'),
       shareActive = jsonField<bool>(json, 'share_active'),
       onlinePayment = jsonField<String?>(json, 'online_payment');

  final int id;
  final String? number;
  final String status;
  final String? clientName;
  final String? clientEmail;
  final String? clientAddress;
  final List<InvoiceLine> lines;
  final num subtotal;
  final num tax;
  final num discount;
  final num? cgst;
  final num? sgst;
  final num? igst;
  final num total;
  final String? taxMode;
  final String? sellerGstin;
  final String? buyerGstin;
  final String? placeOfSupply;
  final String? issued;
  final String? due;
  final String? paidAt;
  final bool shareActive;
  final String? irn;
  final bool irnTest;

  /// `live`, `test`, or null where no IRN can be generated.
  final String? einvoiceMode;

  /// `live`, `test`, or null where the customer cannot pay online.
  final String? onlinePayment;
  final String? ackNo;
  final String? ackDate;

  /// Same split as `InvoiceGstSummary.jsx`; amounts are the server's.
  List<(String, num?)> get taxRows => switch (taxMode) {
    'intra' => [('CGST', cgst), ('SGST', sgst)],
    'inter' => [('IGST', igst)],
    _ => [('Tax', tax)],
  };

  String get label => number ?? '#$id';

  /// Days from issue to due date.
  int? get termDays {
    final from = DateTime.tryParse(issued ?? '');
    final to = DateTime.tryParse(due ?? '');
    return from == null || to == null ? null : to.difference(from).inDays;
  }

  /// The states the server can still collect money for.
  bool get isPayable =>
      const {'Pending', 'Overdue'}.contains(status) && total > 0;
}

/// `/api/purchase/sales/{id}`.
class SaleDetail {
  SaleDetail.fromJson(Map<String, dynamic> json)
    : this._(json, jsonObject(json['deal']));

  SaleDetail._(Map<String, dynamic> json, Map<String, dynamic> deal)
    : id = jsonField<int>(json, 'id'),
      number = jsonField<String?>(json, 'number'),
      status = _status(json),
      clientName = jsonField<String?>(jsonObject(json['client']), 'name'),
      clientEmail = jsonField<String?>(jsonObject(json['client']), 'email'),
      salesperson = jsonField<String?>(jsonObject(json['salesperson']), 'name'),
      amount = jsonField<num>(deal, 'amount'),
      subtotal = jsonField<num?>(deal, 'subtotal'),
      tax = jsonField<num?>(deal, 'tax'),
      discount = jsonField<num?>(deal, 'discount'),
      lines = jsonList(deal, 'items').map(InvoiceLine.fromSale).toList();

  final int id;
  final String? number;
  final String status;
  final String? clientName;
  final String? clientEmail;
  final String? salesperson;
  final num amount;
  final num? subtotal;
  final num? tax;
  final num? discount;
  final List<InvoiceLine> lines;

  String get label => number ?? '#$id';

  /// Discount as a share of the subtotal, as the web page works it out.
  double get discountPercent {
    final base = (subtotal ?? 0) == 0 ? amount : subtotal!;
    return base <= 0 ? 0 : (discount ?? 0) * 100 / base;
  }
}

class PurchaseDashboard {
  PurchaseDashboard.fromJson(Map<String, dynamic> json)
    : kpis = jsonList(json, 'kpis')
          .map(
            (kpi) => (
              id: jsonField<int>(kpi, 'id'),
              label: jsonField<String>(kpi, 'label'),
              value: jsonField<num>(kpi, 'value'),
            ),
          )
          .toList(),
      queue = jsonList(
        json,
        'approval_queue',
      ).map(InvoiceRow.fromQueue).toList(),
      health = [
        for (final (key, label) in const [
          ('paid', 'Paid'),
          ('pending', 'Pending'),
          ('overdue', 'Overdue'),
          ('draft', 'Draft'),
        ])
          (
            label: label,
            count: jsonField<int>(jsonObject(json['invoice_health']), key),
          ),
      ];

  final List<({int id, String label, num value})> kpis;
  final List<InvoiceRow> queue;
  final List<({String label, int count})> health;
}

typedef PurchaseAlert = ({
  String title,
  String message,
  String severity,
  String category,
  String detected,
  List<String> evidence,
});

class PurchaseMonitoring {
  PurchaseMonitoring.fromJson(Map<String, dynamic> json)
    : this._(json, jsonObject(json['metrics']));

  PurchaseMonitoring._(Map<String, dynamic> json, Map<String, dynamic> metrics)
    : alerts = jsonList(json, 'alerts')
          .map(
            (alert) => (
              title: jsonField<String>(alert, 'title'),
              message: jsonField<String>(alert, 'message'),
              severity: jsonField<String>(alert, 'severity'),
              category: jsonField<String>(alert, 'category'),
              detected: jsonField<String>(alert, 'detected'),
              evidence: jsonField<List<dynamic>>(
                alert,
                'evidence',
              ).cast<String>(),
            ),
          )
          .toList(),
      riskTrend = jsonList(json, 'risk_trend')
          .map(
            (point) => (
              day: jsonField<String>(point, 'date'),
              value: jsonField<int>(point, 'value'),
            ),
          )
          .toList(),
      trend = jsonField<String>(jsonObject(json['summary']), 'trendDirection'),
      pendingInvoices = jsonField<int>(metrics, 'pending_invoices'),
      overdueInvoices = jsonField<int>(metrics, 'overdue_invoices'),
      totalInvoices = jsonField<int>(metrics, 'total_invoices'),
      overdueAmount = jsonField<num>(metrics, 'overdue_amount'),
      pendingAmount = jsonField<num>(metrics, 'pending_amount'),
      paidAmount = jsonField<num>(metrics, 'paid_amount'),
      settlementRate = jsonField<num>(metrics, 'settlement_rate');

  final List<PurchaseAlert> alerts;
  final List<({String day, int value})> riskTrend;
  final String trend;
  final int pendingInvoices;
  final int overdueInvoices;
  final int totalInvoices;
  final num overdueAmount;
  final num pendingAmount;
  final num paidAmount;
  final num settlementRate;
}

/// The counts the purchase invoice list sends with every page.
class InvoiceSummary {
  InvoiceSummary.fromJson(Map<String, dynamic> json)
    : paid = jsonField<int>(json, 'paid'),
      pending = jsonField<int>(json, 'pending'),
      overdue = jsonField<int>(json, 'overdue'),
      draft = jsonField<int>(json, 'draft'),
      outstanding = jsonField<num>(json, 'total_outstanding');

  final int paid;
  final int pending;
  final int overdue;
  final int draft;
  final num outstanding;
}
