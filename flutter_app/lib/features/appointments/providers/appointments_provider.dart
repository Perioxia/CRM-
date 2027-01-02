import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/meeting_item.dart';
import 'package:perioxia_crm/data/repositories/meeting_repository.dart';

/// Null means no bucket filter (all meetings in scope).
final appointmentBucketProvider = NotifierProvider<AppointmentBucket, String?>(
  AppointmentBucket.new,
);

class AppointmentBucket extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? bucket) => state = bucket;
}

final appointmentSummaryProvider = FutureProvider.autoDispose<MeetingSummary>(
  (ref) => ref.watch(meetingRepositoryProvider).summary(),
);

/// The meetings of one month, for the calendar view.
final appointmentMonthProvider = FutureProvider.autoDispose
    .family<List<MeetingItem>, DateTime>((ref, month) async {
      final page = await ref
          .watch(meetingRepositoryProvider)
          .list(
            from: month,
            before: DateTime(month.year, month.month + 1),
            limit: 500,
          );
      return page.items;
    });
