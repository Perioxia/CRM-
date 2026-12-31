import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:url_launcher/url_launcher.dart';

/// Hands the setup link to an authenticator app on this phone, which stands in
/// for scanning a code from another screen.
class OpenAuthenticatorButton extends StatelessWidget {
  const OpenAuthenticatorButton(this.uri, {super.key});

  final String uri;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => runWrite(context, () async {
      final opened = await launchUrl(
        Uri.parse(uri),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const ApiException(
          message: 'No authenticator app can open this link.',
        );
      }
    }),
    icon: const Icon(Icons.open_in_new, size: 18),
    label: Text(context.t('Open in authenticator app')),
  );
}

/// Freshly issued recovery codes, with the ways to keep them.
class RecoveryCodes extends ConsumerWidget {
  const RecoveryCodes({
    super.key,
    required this.codes,
    required this.doneLabel,
    required this.onDone,
  });

  final List<String> codes;

  /// Already translated.
  final String doneLabel;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.t('Save these recovery codes:'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      Text(
        context.t(
          'Each code can be used once to sign in if you lose access to your authenticator app. You will not see them again.',
        ),
      ),
      const SizedBox(height: 12),
      SelectableText(
        codes.join('\n'),
        style: const TextStyle(fontFamily: 'monospace'),
      ),
      Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: () => copyText(context, codes.join('\n')),
            icon: const Icon(Icons.copy, size: 18),
            label: Text(context.t('Copy codes')),
          ),
          TextButton.icon(
            onPressed: () => runWrite(
              context,
              () => ref.read(textFileSharerProvider)(
                'recovery-codes.txt',
                'text/plain',
                '${codes.join('\n')}\n',
              ),
            ),
            icon: const Icon(Icons.download_outlined, size: 18),
            label: Text(context.t('Download as .txt')),
          ),
        ],
      ),
      const SizedBox(height: 8),
      FilledButton(
        style: tallButton,
        onPressed: onDone,
        child: Text(doneLabel),
      ),
    ],
  );
}
