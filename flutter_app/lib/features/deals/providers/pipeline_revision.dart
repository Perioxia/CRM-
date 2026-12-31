import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counts writes to deals, quotes and accounts so that what is on screen loads
/// again. Read the notifier before awaiting a write: it outlives the screen.
final pipelineRevisionProvider = NotifierProvider<PipelineRevision, int>(
  PipelineRevision.new,
);

class PipelineRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

extension RefreshOnWrite on Ref {
  /// Loads again after a write, keeping what is shown until the answer arrives.
  void refreshOnPipelineWrite() =>
      listen(pipelineRevisionProvider, (_, _) => invalidateSelf());
}
