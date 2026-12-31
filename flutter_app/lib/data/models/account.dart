import 'package:perioxia_crm/data/models/json_num.dart';

class AccountContact {
  const AccountContact({required this.id, required this.name, this.email});

  final int id;
  final String name;
  final String? email;

  factory AccountContact.fromJson(Map<String, dynamic> json) => AccountContact(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    email: json['email'] as String?,
  );
}

class Account {
  const Account({
    required this.id,
    required this.name,
    this.website,
    this.phone,
    this.gstin,
    this.address,
    this.industry,
    this.linkedinUrl,
    this.contactCount = 0,
    this.contacts = const [],
  });

  final int id;
  final String name;
  final String? website;
  final String? phone;
  final String? gstin;
  final String? address;
  final String? industry;
  final String? linkedinUrl;
  final int contactCount;
  final List<AccountContact> contacts;

  factory Account.fromJson(Map<String, dynamic> json) => Account(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    website: json['website'] as String?,
    phone: json['phone'] as String?,
    gstin: json['gstin'] as String?,
    address: json['address'] as String?,
    industry: json['industry'] as String?,
    linkedinUrl: json['linkedin_url'] as String?,
    contactCount: parseInt(json['contact_count']) ?? 0,
    contacts: [
      for (final row in json['contacts'] as List? ?? const [])
        AccountContact.fromJson(row as Map<String, dynamic>),
    ],
  );
}
