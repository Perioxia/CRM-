import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Calls [onRefresh] on a timer while the app is in front and this page is the
/// one shown, and again when the app comes back.
class LiveRefresh extends StatefulWidget {
  const LiveRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.interval = const Duration(seconds: 30),
  });

  final VoidCallback onRefresh;
  final Widget child;
  final Duration interval;

  @override
  State<LiveRefresh> createState() => _LiveRefreshState();
}

class _LiveRefreshState extends State<LiveRefresh> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) => _refresh());
  }

  void _refresh() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      widget.onRefresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _start();
    } else {
      _timer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
