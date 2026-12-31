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
