import 'package:perioxia_crm/data/models/json_num.dart';

class QuoteLine {
  const QuoteLine({
    required this.description,
    required this.quantity,
    this.unitPrice,
    this.total,
    this.hsn,
    this.taxRate,
    this.tax,
  });

  final String description;
  final int quantity;
  final num? unitPrice;
  final num? total;
  final String? hsn;
  final num? taxRate;
  final num? tax;

  factory QuoteLine.fromJson(Map<String, dynamic> json) => QuoteLine(
    description: json['description'] as String? ?? '',
    quantity: parseInt(json['quantity']) ?? 0,
    unitPrice: parseNum(json['unit_price']),
    total: parseNum(json['total']),
    hsn: json['hsn'] as String?,
    taxRate: parseNum(json['tax_rate']),
    tax: parseNum(json['tax']),
  );
}

class Quote {
  const Quote({
    required this.id,
    required this.number,
    required this.clientId,
    required this.status,
    required this.shareActive,
    this.title,
    this.planName,
    this.dealId,
    this.subtotal,
    this.tax,
    this.total,
    this.cgst,
    this.sgst,
    this.igst,
    this.taxMode,
    this.sellerGstin,
    this.buyerGstin,
    this.placeOfSupply,
    this.notes,
    this.invoiceId,
    this.salesOrderId,
    this.approvalStatus,
    this.paymentUrl,
    this.project,
    this.website,
    this.validityDays,
    this.billingInterval,
    this.executiveSummary,
    this.scopeText,
    this.createdAt,
    this.lines = const [],
  });

  final int id;
  final String number;
  final int clientId;
  final String status;

  /// A public link to this quote is live.
  final bool shareActive;
  final String? title;
  final String? planName;
  final int? dealId;
  final num? subtotal;
  final num? tax;
  final num? total;
  final num? cgst;
  final num? sgst;
  final num? igst;
  final String? taxMode;
  final String? sellerGstin;
  final String? buyerGstin;
  final String? placeOfSupply;
  final String? notes;
  final int? invoiceId;
  final int? salesOrderId;
  final String? approvalStatus;
  final String? paymentUrl;
  final String? project;
  final String? website;
  final int? validityDays;
  final String? billingInterval;
  final String? executiveSummary;
  final String? scopeText;
  final String? createdAt;
  final List<QuoteLine> lines;

  String get heading => planName ?? title ?? number;
  bool get isDraft => status == 'draft';
  bool get isMonthly => billingInterval == 'monthly';
  bool get approvalPending => approvalStatus == 'pending';
  bool get approvalRejected => approvalStatus == 'rejected';

  factory Quote.fromJson(Map<String, dynamic> json) => Quote(
    id: json['id'] as int,
    number: json['quote_number'] as String? ?? '',
    clientId: json['client_id'] as int,
    status: json['status'] as String? ?? 'draft',
    shareActive: json['share_active'] as bool,
    title: json['title'] as String?,
    planName: json['plan_name'] as String?,
    dealId: json['deal_id'] as int?,
    subtotal: parseNum(json['subtotal']),
    tax: parseNum(json['tax']),
    total: parseNum(json['total']),
    cgst: parseNum(json['cgst']),
    sgst: parseNum(json['sgst']),
    igst: parseNum(json['igst']),
    taxMode: json['tax_mode'] as String?,
    sellerGstin: json['seller_gstin'] as String?,
    buyerGstin: json['buyer_gstin'] as String?,
    placeOfSupply: json['place_of_supply'] as String?,
    notes: json['notes'] as String?,
    invoiceId: json['invoice_id'] as int?,
    salesOrderId: json['sales_order_id'] as int?,
    approvalStatus: json['approval_status'] as String?,
    paymentUrl: json['payment_url'] as String?,
    project: json['project'] as String?,
    website: json['website'] as String?,
    validityDays: parseInt(json['validity_days']),
    billingInterval: json['billing_interval'] as String?,
    executiveSummary: json['executive_summary'] as String?,
    scopeText: json['scope_text'] as String?,
    createdAt: json['created_at'] as String?,
    lines: [
      for (final row in json['items'] as List? ?? const [])
        QuoteLine.fromJson(row as Map<String, dynamic>),
    ],
  );
}

class QuotePlan {
  const QuotePlan({
    required this.id,
    required this.name,
    this.tagline,
    this.billingInterval = 'monthly',
    this.defaultFee,
    this.feeInclusive = true,
    this.scopeText,
  });

  final int id;
  final String name;
  final String? tagline;
  final String billingInterval;
  final num? defaultFee;
  final bool feeInclusive;
  final String? scopeText;

  factory QuotePlan.fromJson(Map<String, dynamic> json) => QuotePlan(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    tagline: json['tagline'] as String?,
    billingInterval: json['billing_interval'] as String? ?? 'monthly',
    defaultFee: parseNum(json['default_fee']),
    feeInclusive: json['fee_inclusive'] != false,
    scopeText: json['scope_text'] as String?,
  );
}
