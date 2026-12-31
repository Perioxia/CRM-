import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/share.dart';
import 'package:perioxia_crm/features/public/open_page_button.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Public pages live on the web host, which is also the API host.
String publicUrl(String path) =>
    Uri.parse(AppConstants.apiBaseUrl).resolve(path).toString();

/// Where the share sheet opens from on a tablet.
Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

/// The staff side of a client share link, as `ShareLinkControls.jsx`: make or
/// renew it, copy or send it, and revoke it.
class ShareLinkControls extends ConsumerStatefulWidget {
  const ShareLinkControls({
    super.key,
    required this.shareActive,
    required this.create,
    required this.revoke,
    required this.replaceMessage,
    required this.revokeMessage,
    required this.onChanged,
    this.reloading = false,
    this.extra,
    this.footer = const [],
  });

  final bool shareActive;

  /// Returns the public path of the new link; any older link stops working.
  final Future<String> Function() create;
  final Future<void> Function() revoke;

  /// Already translated, naming the record.
  final String replaceMessage;
  final String revokeMessage;
  final VoidCallback onChanged;

  /// The record is being fetched again, so writes wait for it.
  final bool reloading;

  /// Further buttons on the same row, sharing its busy state.
  final List<Widget> Function(BuildContext context, WriteRunner? run)? extra;
  final List<Widget> footer;

  @override
  ConsumerState<ShareLinkControls> createState() => _ShareLinkControlsState();
}

class _ShareLinkControlsState extends ConsumerState<ShareLinkControls>
    with AutomaticKeepAliveClientMixin {
  String? _url;

  /// The link cannot be read back, so it must survive being scrolled away.
  @override
  bool get wantKeepAlive => _url != null;

  Future<void> _create(BuildContext context, WriteRunner run) async {
    if (widget.shareActive &&
        !await confirmAction(
          context,
          title: 'New share link?',
          message: widget.replaceMessage,
          action: 'Create new link',
        )) {
      return;
    }
    await run(
      () async {
        final path = await widget.create();
        if (!mounted) return;
        setState(() => _url = publicUrl(path));
        updateKeepAlive();
      },
      success: 'Share link ready',
      onSuccess: widget.onChanged,
    );
  }

  Future<void> _revoke(BuildContext context, WriteRunner run) async {
    final confirmed = await confirmAction(
      context,
      title: 'Revoke share link?',
      message: widget.revokeMessage,
      action: 'Revoke',
      destructive: true,
    );
    if (!confirmed) return;
    await run(
      () async {
        await widget.revoke();
        if (!mounted) return;
        setState(() => _url = null);
        updateKeepAlive();
      },
      success: 'Share link revoked',
      onSuccess: widget.onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return WriteBuilder(
      builder: (context, run) {
        final enabled = run != null && !widget.reloading;
        return SectionCard(
          title: 'Share',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...?widget.extra?.call(context, run),
                OutlinedButton.icon(
                  onPressed: enabled ? () => _create(context, run) : null,
                  icon: const Icon(Icons.link, size: 18),
                  label: Text(
                    context.t(
                      widget.shareActive
                          ? 'Regenerate link'
                          : 'Client share link',
                    ),
                  ),
                ),
                if (widget.shareActive)
                  TextButton(
                    onPressed: enabled ? () => _revoke(context, run) : null,
                    child: Text(context.t('Revoke link')),
                  ),
              ],
            ),
            if (run == null) const LinearProgressIndicator(),
            if (widget.shareActive && _url == null)
              Text(
                context.t(
                  'Link active — regenerate to get a new copyable URL.',
                ),
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
            if (_url != null) LinkRow('Share link', _url!),
            ...widget.footer,
          ],
        );
      },
    );
  }
}

/// A link with copy and share buttons.
class LinkRow extends ConsumerWidget {
  const LinkRow(this.title, this.url, {super.key});

  /// English source string.
  final String title;
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t(title)),
                SelectableText(url, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          OpenPageButton(url),
          IconButton(
            tooltip: context.t('Copy link'),
            icon: const Icon(Icons.copy, size: 20),
            onPressed: () => runWrite(
              context,
              () => Clipboard.setData(ClipboardData(text: url)),
              success: 'Link copied',
            ),
          ),
          IconButton(
            tooltip: context.t('Share link'),
            icon: const Icon(Icons.share_outlined, size: 20),
            onPressed: () => runWrite(
              context,
              () => ref.read(sharerProvider).text(url, shareOrigin(context)),
            ),
          ),
        ],
      ),
    );
  }
}
