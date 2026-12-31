import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

/// The frame of a public page: no CRM navigation, and a way out of it when it
/// was opened from a link.
class PublicScaffold extends StatelessWidget {
  const PublicScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
  });

  /// Already translated.
  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title, overflow: TextOverflow.ellipsis),
      leading: context.canPop()
          ? const BackButton()
          : IconButton(
              tooltip: context.t('Close'),
              icon: const Icon(Icons.close),
              // Signed in, this lands on the home screen instead.
              onPressed: () => context.go('/login'),
            ),
      actions: actions,
    ),
    body: SafeArea(child: child),
  );
}

/// A centred heading and line, for an outcome or a dead link.
class PublicMessage extends StatelessWidget {
  const PublicMessage({super.key, this.title, required this.message});

  /// English source strings.
  final String? title;
  final String message;

  @override
  Widget build(BuildContext context) => ScrollableFill(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Text(
              context.t(title!),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
          ],
          Text(
            context.t(message),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.desk.textSecondary),
          ),
        ],
      ),
    ),
  );
}

/// The server could not be reached, or answered with something unexpected.
class PublicLoadError extends StatelessWidget {
  const PublicLoadError({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ScrollableFill(
    child: ErrorBanner(
      message: context.t(errorMessage(error)),
      onRetry: onRetry,
    ),
  );
}
