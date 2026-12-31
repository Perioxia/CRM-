import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/public/public_links.dart';

/// Beside a link staff send out: see the page as the customer will. Shows
/// nothing for any other value.
class OpenPageButton extends StatelessWidget {
  const OpenPageButton(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) {
    final location = customerPageLocation(url);
    if (location == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: context.t('Open page'),
      icon: const Icon(Icons.open_in_new, size: 20),
      onPressed: () => context.push(location),
    );
  }
}
