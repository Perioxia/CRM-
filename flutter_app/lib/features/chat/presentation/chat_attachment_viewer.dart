import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';
import 'package:video_player/video_player.dart';

/// A photo, video or voice note shown inside the app, with a way out to the
/// phone's own apps for saving it.
class ChatAttachmentViewer extends ConsumerWidget {
  const ChatAttachmentViewer({
    super.key,
    required this.url,
    required this.category,
    required this.title,
  });

  final Uri url;

  /// `image`, `video` or `audio`.
  final String category;
  final String title;

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.t('Could not open the file');
    var opened = false;
    try {
      opened = await ref.read(chatUrlOpenerProvider)(url);
    } catch (error) {
      debugPrint('Opening an attachment failed: ${error.runtimeType}');
    }
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(title, overflow: TextOverflow.ellipsis),
      actions: [
        IconButton(
          tooltip: context.t('Download'),
          onPressed: () => _download(context, ref),
          icon: const Icon(Icons.download),
        ),
      ],
    ),
    body: SafeArea(
      child: category == 'image'
          ? InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: Image.network(
                  url.toString(),
                  semanticLabel: title,
                  errorBuilder: (context, _, _) =>
                      const _Unplayable('File unavailable'),
                ),
              ),
            )
          : _Player(url: url, audio: category == 'audio'),
    ),
  );
}

class _Unplayable extends StatelessWidget {
  const _Unplayable(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        context.t(message),
        textAlign: TextAlign.center,
        style: TextStyle(color: context.desk.textSecondary),
      ),
    ),
  );
}

class _Player extends StatefulWidget {
  const _Player({required this.url, required this.audio});

  final Uri url;
  final bool audio;

  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  late final _controller = VideoPlayerController.networkUrl(widget.url);
  Object? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await _controller.play();
    } catch (error) {
      debugPrint('Playing an attachment failed: ${error.runtimeType}');
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return const _Unplayable(
        'This file cannot be played here. Download it instead.',
      );
    }
    if (!_ready) return const Center(child: CircularProgressIndicator());
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, _) => Column(
        children: [
          Expanded(
            child: Center(
              child: widget.audio
                  ? Icon(Icons.audiotrack, size: 64, color: context.desk.accent)
                  : AspectRatio(
                      aspectRatio: value.aspectRatio,
                      child: VideoPlayer(_controller),
                    ),
            ),
          ),
          VideoProgressIndicator(_controller, allowScrubbing: true),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton.filled(
                  tooltip: context.t(value.isPlaying ? 'Pause' : 'Play'),
                  onPressed: () => value.isPlaying
                      ? _controller.pause()
                      : _controller.play(),
                  icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${_at(value.position)} / ${_at(value.duration)}',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _at(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
