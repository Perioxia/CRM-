/// Plain-language lines for the assistant's known tools, ported from
/// `summarizeToolResult` in the web's AICompanyAssistant.jsx. A line is an
/// English source string and its arguments.
library;

import 'package:intl/intl.dart';

typedef SummaryLine = (String source, Map<String, Object?> args);

String _number(Object? raw) {
  final value = raw is num ? raw : num.tryParse('$raw');
  return value == null
      ? '—'
      : NumberFormat.decimalPatternDigits(
          locale: 'en_IN',
          decimalDigits: value == value.roundToDouble() ? 0 : 2,
        ).format(value);
}

Map<String, dynamic> _map(Object? raw) =>
    raw is Map<String, dynamic> ? raw : const {};

Object? _pick(Map<String, dynamic> source, String lowerKey) {
  if (source.containsKey(lowerKey)) return source[lowerKey];
  for (final entry in source.entries) {
    if (entry.key.toLowerCase() == lowerKey) return entry.value;
  }
  return null;
}

/// `"A" (#1), "B" (#2) …` for the first [count] of [rows].
String _preview(
  List<dynamic> rows,
  String key,
  int count, {
  bool quote = true,
}) {
  final names = rows
      .take(count)
      .map((row) {
        final item = _map(row);
        final name = item[key];
        if (name == null) return '#${item['id']}';
        return quote ? '“$name” (#${item['id']})' : '$name (#${item['id']})';
      })
      .join(', ');
  return '${rows.length}${names.isEmpty ? '' : ': $names'}'
      '${rows.length > count ? ' …' : ''}';
}

/// Tool results are free-form, so a missing key drops its line rather than
/// failing the whole reply. Empty when there is nothing to say.
List<SummaryLine> summarizeTool(
  String action,
  Map<String, dynamic> params,
  Map<String, dynamic> result,
) {
  if (result['status'] == 'dry_run') {
    return const [('Preview only — this change was not saved.', {})];
  }
  switch (action) {
    case 'business_snapshot':
      final leads = _map(_pick(result, 'leads'));
      final tasks = _map(_pick(result, 'tasks'));
      final invoices = _map(_pick(result, 'invoices'));
      return [
        (
          'Leads: {total} total — {won} won, {lost} lost, {active} still active.',
          {
            'total': _number(leads['total']),
            'won': _number(leads['converted']),
            'lost': _number(leads['lost']),
            'active': _number(leads['active']),
          },
        ),
        if (tasks['open'] != null || tasks['completed'] != null)
          (
            'Tasks: {open} open, {completed} completed.',
            {
              'open': _number(tasks['open']),
              'completed': _number(tasks['completed']),
            },
          ),
        if (invoices['total'] != null || invoices['paid_revenue'] != null)
          (
            'Invoices: {total} records — paid {paid}, billed {billed}, overdue {overdue}.',
            {
              'total': _number(invoices['total']),
              'paid': _number(invoices['paid_revenue']),
              'billed': _number(invoices['billed_revenue']),
              'overdue': _number(invoices['overdue_revenue']),
            },
          ),
        if (invoices['pending'] != null)
          (
            '{count} invoice(s) pending or overdue.',
            {'count': _number(invoices['pending'])},
          ),
        if (result['teams'] != null)
          ('Teams in company: {count}.', {'count': _number(result['teams'])}),
      ];
    case 'revenue_summary':
      final period = '${params['period'] ?? result['period'] ?? 'period'}';
      final label = '${result['period_label'] ?? ''}';
      return [
        (
          '{period}: {count} invoices.',
          {
            'period':
                '${period[0].toUpperCase()}${period.substring(1)}'
                '${label.isEmpty ? '' : ' ($label)'}',
            'count': _number(result['invoice_count']),
          },
        ),
        (
          'Billed {billed}, collected (paid) {paid}, pending {pending}, overdue {overdue}.',
          {
            'billed': _number(result['billed_revenue']),
            'paid': _number(result['paid_revenue']),
            'pending': _number(result['pending_revenue']),
            'overdue': _number(result['overdue_revenue']),
          },
        ),
      ];
    case 'monthly_best_sales_exec':
      final top = result['top_sales_exec'];
      if (top is! Map<String, dynamic>) {
        return const [
          (
            'No sales users or no activity recorded for that month — nobody to rank yet.',
            {},
          ),
        ];
      }
      return [
        (
          'Top seller: {name} — paid revenue {revenue}, {count} conversions in period.',
          {
            'name': top['name'] ?? '—',
            'revenue': _number(top['revenue']),
            'count': _number(top['converted_leads']),
          },
        ),
      ];
    case 'get_best_manager':
      final top = result['top_manager'];
      if (top == null) {
        return const [
          (
            'There are no users with the manager role in this company, so nobody can be ranked as “best manager” yet. Add at least one manager, then ask again.',
            {},
          ),
        ];
      }
      if (top is! Map<String, dynamic>) {
        return [
          (
            'Standout manager (by team revenue attribution): {name}.',
            {'name': top},
          ),
        ];
      }
      return [
        (
          'Standout manager: {name} — attributed paid revenue from their teams: {revenue}.',
          {'name': top['name'] ?? '—', 'revenue': _number(top['revenue'])},
        ),
      ];
    case 'team_performance_summary':
      if (result['member_stats'] == null && result['teams_managed'] == null) {
        return const [];
      }
      final names = result['teams_managed'];
      final stats = result['member_stats'];
      final ranked = [if (stats is List) ...stats.map(_map)]
        ..sort(
          (a, b) => ((b['revenue'] as num?) ?? 0).compareTo(
            (a['revenue'] as num?) ?? 0,
          ),
        );
      return [
        if (names is List && names.isNotEmpty)
          (
            'Teams you’re on: {names} ({period} window).',
            {
              'names': names.join(', '),
              'period':
                  result['period_examined'] ?? params['period'] ?? 'month',
            },
          ),
        (
          'Combined: {converted} leads converted, {tasks} tasks completed, {revenue} paid revenue.',
          {
            'converted': _number(result['total_converted_leads']),
            'tasks': _number(result['total_completed_tasks']),
            'revenue': _number(result['total_revenue_generated']),
          },
        ),
        if (ranked.isNotEmpty)
          (
            'Top contributors: {names}.',
            {
              'names': ranked
                  .take(3)
                  .map((s) => '${s['name']} (${_number(s['revenue'])})')
                  .join(' · '),
            },
          ),
      ];
    case 'create_team':
      final team = result['team'] is Map<String, dynamic>
          ? _map(result['team'])
          : result;
      if (team['name'] == null && team['id'] == null) {
        return const [];
      }
      return [
        ('Team “{name}” created.', {'name': team['name'] ?? '#${team['id']}'}),
      ];
    case 'create_team_with_members':
      final team = _map(result['team']);
      final added = result['members_added'];
      final skipped = result['members_skipped'];
      return [
        if (team['name'] != null)
          ('Team “{name}” is set up.', {'name': team['name']}),
        if (added is List)
          ('{count} member(s) added.', {'count': added.length}),
        if (skipped is List && skipped.isNotEmpty)
          (
            '{count} could not be added (wrong role, missing user, or duplicate).',
            {'count': skipped.length},
          ),
      ];
    case 'create_top_performing_team':
      final team = result['team'];
      if (team is! Map<String, dynamic>) {
        return const [];
      }
      final added = result['members_added'];
      return [
        (
          'Team “{name}” created with {count} top performer(s) plus the assigned lead.',
          {'name': team['name'], 'count': added is List ? added.length : 0},
        ),
      ];
    case 'create_ledger_entry':
      if (result['ledger_slug'] == null && result['id'] == null) {
        return const [];
      }
      return [
        (
          'Recorded in ledger “{ledger}” (entry #{id}).',
          {'ledger': result['ledger_slug'], 'id': result['id']},
        ),
      ];
    case 'create_task':
      if (result['id'] == null && result['title'] == null) {
        return const [];
      }
      return [
        (
          'Task created: “{title}” (#{id}).',
          {'title': result['title'], 'id': result['id']},
        ),
      ];
    case 'list_teams' when result['teams'] is List:
      return [
        (
          'Teams: {list}.',
          {'list': _preview(result['teams'] as List, 'name', 5)},
        ),
      ];
    case 'list_company_users' when result['users'] is List:
      return [
        (
          'Users: {list}.',
          {
            'list': _preview(
              result['users'] as List,
              'full_name',
              5,
              quote: false,
            ),
          },
        ),
      ];
    case 'list_tasks' when result['tasks'] is List:
      return [
        (
          'Tasks: {list}.',
          {'list': _preview(result['tasks'] as List, 'title', 4)},
        ),
      ];
    case 'complete_task' when result['task_id'] != null:
      return [
        ('Task #{id} completed.', {'id': result['task_id']}),
      ];
    case 'update_task'
        when result['task_id'] != null && result['updated'] != null:
      return [
        ('Task #{id} updated.', {'id': result['task_id']}),
      ];
    case 'delete_task' when result['deleted_task_id'] != null:
      return [
        ('Task #{id} deleted.', {'id': result['deleted_task_id']}),
      ];
    default:
      return const [];
  }
}
