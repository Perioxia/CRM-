import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/public/public_repository.dart';
import 'package:perioxia_crm/features/public/public_scaffold.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';

/// `/book/manage/:key`: a guest moves or cancels the meeting they booked.
class ManageBookingScreen extends ConsumerStatefulWidget {
  const ManageBookingScreen({super.key, required this.bookingKey});

  final String bookingKey;

  @override
  ConsumerState<ManageBookingScreen> createState() => _ManageBookingState();
}

class _ManageBookingState extends ConsumerState<ManageBookingScreen> {
  bool _busy = false;
  String? _note;
  String? _error;

  Future<void> _send(
    Future<void> Function(PublicRepository repository) action,
    String done,
  ) async {
    setState(() {
      _busy = true;
      _note = null;
      _error = null;
    });
    try {
      await action(ref.read(publicRepositoryProvider));
      if (mounted) setState(() => _note = done);
      ref.invalidate(guestBookingProvider(widget.bookingKey));
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = submitError(
          error,
          invalid: 'Please pick a future time.',
          tooMany: 'Too many submissions. Please try again later.',
          fallback: 'Could not change the booking. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reschedule() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) return;
    final start = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    await _send(
      (repository) => repository.rescheduleBooking(widget.bookingKey, start),
      'Your meeting has been moved.',
    );
  }

  Future<void> _cancel() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.t('Cancel this meeting?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.t('Keep it')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.t('Cancel meeting')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _send(
      (repository) => repository.cancelBooking(widget.bookingKey),
      'Your meeting is cancelled.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = guestBookingProvider(widget.bookingKey);
    return PublicScaffold(
      title: context.t('Your meeting'),
      child: ref
          .watch(provider)
          .when(
            loading: () => const AppLoadingIndicator(),
            error: (error, _) => isDeadLink(error)
                ? const PublicMessage(
                    message: 'This booking link is not valid.',
                  )
                : PublicLoadError(
                    error: error,
                    onRetry: () => ref.invalidate(provider),
                  ),
            data: (booking) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  context.t('Your meeting with {name}', {
                    'name': booking.hostName,
                  }),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  booking.companyName,
                  style: TextStyle(color: context.desk.textSecondary),
                ),
                const SizedBox(height: 12),
                Text(
                  booking.cancelled
                      ? context.t('Cancelled')
                      : formatDateTime(booking.startsAt),
                ),
                if (_note != null)
                  Text(
                    context.t(_note!),
                    style: TextStyle(color: context.desk.success),
                  ),
                if (_error != null)
                  Text(
                    context.t(_error!),
                    style: TextStyle(color: context.desk.error),
                  ),
                const SizedBox(height: 16),
                if (booking.canChange) ...[
                  FilledButton(
                    onPressed: _busy ? null : _reschedule,
                    child: Text(context.t('Reschedule')),
                  ),
                  OutlinedButton(
                    onPressed: _busy ? null : _cancel,
                    child: Text(context.t('Cancel meeting')),
                  ),
                ] else
                  Text(
                    context.t('This meeting can no longer be changed.'),
                    style: TextStyle(color: context.desk.textSecondary),
                  ),
              ],
            ),
          ),
    );
  }
}
