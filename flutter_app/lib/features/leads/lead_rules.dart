import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/lead.dart';

/// What this user may do with this lead, matching the web page and
/// backend/app/services/sales/lead_access.py and lead_ownership.py.
class LeadRules {
  const LeadRules({
    required this.lead,
    required this.role,
    required this.userId,
  });

  final LeadDetail lead;
  final AppRole? role;
  final int? userId;

  bool get _leads => role == AppRole.manager || role == AppRole.md;

  /// A rep works only on leads they own.
  bool get canWork =>
      _leads || (role == AppRole.sales && lead.assignedToId == userId);

  bool get isConverted => lead.status == 'Converted';
  bool get isLost => lead.status == 'Lost';
  bool get isActive => lead.status == 'Active';

  bool get canClaim => role == AppRole.sales && lead.isOpen;

  /// A manager may not take a lead a rep created from an owner still here.
  bool get canReassign {
    if (isConverted) return false;
    if (role == AppRole.md) return true;
    return role == AppRole.manager &&
        (lead.isOpen ||
            lead.createdByRole != 'sales' ||
            lead.assigneeActive == false);
  }

  bool get canSendToPool => canReassign && !lead.isOpen;
  bool get canMarkLost => canWork && isActive;
  bool get canReopen => canWork && isLost;
  bool get canConvert => canWork && isActive;

  /// Marked converted by a status change that never made the client.
  bool get needsClientRecord =>
      canWork && isConverted && lead.convertedClientId == null;
}

/// Everyone who works leads may see and restore what they could work on.
bool canSeeLeadTrash(AppRole? role) =>
    role == AppRole.sales || role == AppRole.manager || role == AppRole.md;

/// The server lets only admin and md delete for good, and admin has no leads.
bool canPurgeLeads(AppRole? role) => role == AppRole.md;
