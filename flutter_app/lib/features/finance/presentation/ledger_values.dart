import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/repositories/ledger_repository.dart';

/// Columns that hold rupees, whether or not the server marks them so.
bool isMoneyColumn(LedgerColumn column) =>
    column.format == 'currency' ||
    const {
      'amount',
      'cash_in',
      'cash_out',
      'bank_in',
      'bank_out',
    }.contains(column.key);

bool hasValue(Object? value) => value != null && '$value'.isNotEmpty;

/// How a stored cell reads. Entries are free-form, so anything that does not
/// parse is shown as it was saved.
String ledgerCell(LedgerColumn column, Object? value) {
  if (!hasValue(value)) return '—';
  if (column.type == 'date') {
    return parseApiDate(value) == null ? '$value' : formatDate(value);
  }
  if (isMoneyColumn(column)) {
    final amount = num.tryParse('$value');
    if (amount != null) return formatInr(amount);
  }
  return '$value';
}
