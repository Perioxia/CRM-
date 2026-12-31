import 'package:intl/intl.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';

/// A row of `GET /api/clients`.
class Client {
  const Client({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.company,
    this.assignedToName,
    this.accountName,
    this.createdAt,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? company;
  final String? assignedToName;
  final String? accountName;
  final String? createdAt;

  /// The linked account, else the company typed on the client.
  String? get organisation {
    final name = accountName ?? company;
    return name == null || name.isEmpty ? null : name;
  }

  factory Client.fromJson(Map<String, dynamic> json) => Client(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    company: json['company'] as String?,
    assignedToName: json['assigned_to_name'] as String?,
    accountName: json['account_name'] as String?,
    createdAt: json['created_at'] as String?,
  );
}

class ClientInvoice {
  const ClientInvoice({
    required this.id,
    this.number,
    this.total,
    this.status,
    this.issuedDate,
  });

  final int id;
  final String? number;
  final num? total;
  final String? status;
  final String? issuedDate;

  factory ClientInvoice.fromJson(Map<String, dynamic> json) => ClientInvoice(
    id: json['id'] as int,
    number: json['invoice_number'] as String?,
    total: json['total'] as num?,
    status: json['status'] as String?,
    issuedDate: json['issued_date'] as String?,
  );
}

class ClientNote {
  const ClientNote({
    required this.id,
    required this.content,
    this.author,
    this.date,
  });

  final int id;
  final String content;
  final String? author;
  final DateTime? date;

  /// The server writes this date out as `Dec 31, 2026`.
  static final _written = DateFormat('MMM d, yyyy', 'en_US');

  factory ClientNote.fromJson(Map<String, dynamic> json) => ClientNote(
    id: json['id'] as int,
    content: json['content'] as String,
    author: json['author'] as String?,
    date: _written.tryParse(json['date'] as String? ?? ''),
  );
}

class ClientTask {
  const ClientTask({
    required this.id,
    required this.title,
    required this.status,
    this.priority,
    this.due,
  });

  final int id;
  final String title;
  final String status;
  final String? priority;

  /// `Dec 30`, or `No date`.
  final String? due;

  bool get isCompleted => status == 'Completed';

  factory ClientTask.fromJson(Map<String, dynamic> json) => ClientTask(
    id: json['id'] as int,
    title: json['title'] as String,
    status: json['status'] as String,
    priority: json['priority'] as String?,
    due: json['due'] as String?,
  );
}

/// `GET /api/clients/{id}`.
class ClientDetail {
  const ClientDetail({
    required this.id,
    required this.name,
    required this.invoices,
    required this.notes,
    required this.tasks,
    this.email,
    this.phone,
    this.company,
    this.address,
    this.gstin,
    this.accountId,
    this.accountName,
    this.assignedToName,
    this.createdAt,
    this.customFields = const {},
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? company;
  final String? address;
  final String? gstin;
  final int? accountId;
  final String? accountName;
  final String? assignedToName;
  final DateTime? createdAt;
  final Map<String, String?> customFields;
  final List<ClientInvoice> invoices;
  final List<ClientNote> notes;
  final List<ClientTask> tasks;

  factory ClientDetail.fromJson(Map<String, dynamic> json) => ClientDetail(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    company: json['company'] as String?,
    address: json['address'] as String?,
    gstin: json['gstin'] as String?,
    accountId: json['account_id'] as int?,
    accountName: json['account_name'] as String?,
    assignedToName: json['assigned_to_name'] as String?,
    createdAt: parseApiDate(json['created_at']),
    customFields: customValues(json['custom_fields']),
    invoices: jsonRows(json['invoices'], ClientInvoice.fromJson),
    notes: jsonRows(json['notes'], ClientNote.fromJson),
    tasks: jsonRows(json['tasks'], ClientTask.fromJson),
  );
}

class Churn {
  const Churn({required this.reasons, this.risk, this.band});

  /// Null when the client has no invoices to judge by.
  final num? risk;
  final String? band;
  final List<String> reasons;

  factory Churn.fromJson(Map<String, dynamic> json) => Churn(
    risk: json['risk'] as num?,
    band: json['band'] as String?,
    reasons: [for (final line in json['reasons'] as List) line as String],
  );
}

class AccountOption {
  const AccountOption({required this.id, required this.name});

  final int id;
  final String name;

  factory AccountOption.fromJson(Map<String, dynamic> json) =>
      AccountOption(id: json['id'] as int, name: json['name'] as String);
}
