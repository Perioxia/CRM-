import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/data/models/activity.dart';
import 'package:perioxia_crm/data/models/client.dart';
import 'package:perioxia_crm/data/models/follow_up.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/models/task.dart';
import 'package:perioxia_crm/features/dashboard/providers/dashboard_provider.dart';

import 'fixtures.dart';

void main() {
  test('the lead list is read from "items"', () {
    final leads = jsonRows(fixture('leads')['items'], Lead.fromJson);
    expect(leads, hasLength(2));
    expect(leads.first.name, 'Arjun Logistics 45');
    expect(leads.first.assignedToName, 'QA Sales');
    expect(leads.first.teamName, 'QA Alpha');
    expect(leads.first.createdAt, DateTime(2026, 12, 31));
  });

  test('lead detail, score, team, trash', () {
    final lead = LeadDetail.fromJson(fixture('lead_detail'));
    expect(lead.assigneeName, 'QA Sales');
    expect(lead.createdByRole, 'sales');
    expect(lead.tasks.first.title, 'Send proposal 1');
    expect(lead.notes.single.author, 'QA Sales');

    expect(LeadScore.fromJson(fixture('lead_score')).score, 0);
    expect(
      jsonRows(fixture('team_members')['members'], Teammate.fromJson).single.id,
      3,
    );
    expect(
      jsonRows(fixture('lead_trash')['items'], TrashedLead.fromJson).first.name,
      'Priya Studio 46',
    );
  });

  test('clients and churn', () {
    final clients = jsonRows(fixture('clients')['items'], Client.fromJson);
    expect(clients.first.accountName, 'Sahyadri Hospitals');
    final client = ClientDetail.fromJson(fixture('client_detail'));
    expect(client.invoices.first.total, 1768.82);
    expect(client.accountId, 1);
    final churn = Churn.fromJson(fixture('client_churn'));
    expect(churn.band, 'low');
    expect(churn.reasons, hasLength(2));
  });

  test('tasks and follow-ups', () {
    final tasks = jsonRows(fixture('tasks_list')['items'], Task.fromJson);
    expect(tasks.first.due, DateTime(2026, 12, 30));
    expect(tasks.first.entityType, 'Lead');

    final rows = jsonRows(fixture('follow_ups')['items'], FollowUp.fromJson);
    expect(rows.first.leadId, 2);
    expect(rows.first.leadName, 'Diya Clinic 2 - Clinic & Co');
    final now = DateTime(2026, 12, 30, 23);
    expect(rows.first.group(now), FollowUpGroup.overdue);
    expect(rows.last.group(now), FollowUpGroup.today);
    expect(rows.last.group(DateTime(2026, 12, 29)), FollowUpGroup.upcoming);
  });

  test('a lead without a company loses the "None" the server appends', () {
    final row = FollowUp.fromJson({
      'id': 1,
      'lead_id': 2,
      'status': 'Pending',
      'lead_name': 'Asha - None',
    });
    expect(row.leadName, 'Asha');
  });

  test('dashboard', () {
    final data = DashboardData.fromJson(fixture('leads_dashboard'));
    expect(data.totalLeads, 30);
    expect(data.totalRevenue, 26532.3);
    expect(data.priorityTasks.first.overdue, isTrue);
    expect(data.leadsByStatus.single.label, 'Active');
    expect(data.leadsBySource.first.label, 'Referral');
  });

  test('activity', () {
    expect(
      jsonRows(fixture('timeline')['items'], TimelineEntry.fromJson).last.title,
      'Outbound call',
    );
    expect(
      jsonRows(fixture('meetings')['items'], Meeting.fromJson).first.status,
      'scheduled',
    );
    expect(
      jsonRows(
        fixture('calls')['items'],
        CallEntry.fromJson,
      ).single.durationSeconds,
      95,
    );
  });

  test('a missing envelope key is an error, not an empty list or zeros', () {
    expect(
      () => jsonRows(fixture('leads')['leads'], Lead.fromJson),
      throwsA(isA<TypeError>()),
    );
    expect(() => DashboardData.fromJson({}), throwsA(isA<TypeError>()));
    expect(
      () => Lead.fromJson({'id': 1, 'name': 'A'}),
      throwsA(isA<TypeError>()),
    );
    expect(
      () => ClientDetail.fromJson({'id': 1, 'name': 'A'}),
      throwsA(isA<TypeError>()),
    );
  });

  test('legacy lead statuses all count as Active', () {
    for (final raw in ['New', 'Contacted', 'Qualified', 'Proposal', null]) {
      expect(normalizeLeadStatus(raw), 'Active');
    }
    expect(normalizeLeadStatus('Lost Client'), 'Lost');
    expect(normalizeLeadStatus('Converted'), 'Converted');
  });
}
