import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/public/public_scaffold.dart';
import 'package:url_launcher/url_launcher.dart';

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(
      context.t(text),
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

class _Titled extends StatelessWidget {
  const _Titled(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.t(title),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          context.t(body),
          style: TextStyle(color: context.desk.textSecondary),
        ),
      ],
    ),
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('•  '),
        Expanded(child: Text(context.t(text))),
      ],
    ),
  );
}

const _privacyEmail = 'privacy@perioxia.com';

/// The policy of `app/privacy/page.jsx`, readable without signing in.
class PrivacyPolicyScreen extends ConsumerWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    return PublicScaffold(
      title: context.t('Privacy Policy'),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${context.t('Last updated:')} 1 January 2027',
            style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
          ),
          const _Heading('Who we are'),
          Text(
            context.t(
              'Perioxia CRM is a business tool sold to companies. Your company creates the account; you and your colleagues sign in to work leads, follow-ups, and invoices. This policy covers both the web app and the Perioxia CRM mobile app.',
            ),
          ),
          const _Heading('What data we handle'),
          const _Bullet(
            'Your account email, used to sign you in and identify you within your company.',
          ),
          const _Bullet(
            'The CRM records your company already gives you access to — leads, follow-ups, invoices, and related notes.',
          ),
          const _Bullet(
            "Your sign-in token, held on your device in the operating system's secure storage (Keychain / Keystore) so you stay signed in.",
          ),
          const _Heading('Team chat, files and calls'),
          Text(
            context.t(
              'Team chat messages, and any photos, videos, audio or documents you attach, are stored on our servers and shown to the people in that conversation. Message text and file names are encrypted in our database; attached files are stored as uploaded. Chat is not end-to-end encrypted: our server can read it.',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t(
              "Chat messages and files are not deleted automatically, and what you sent stays with your company's records after your own account is deleted. They are not sent to an AI provider.",
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t(
              "Voice calls connect the two devices directly where possible. To set one up, your app or browser contacts connection servers run by Cloudflare and Google, which see your IP address; the other person's device can see it too. We record who called whom and when, but no audio.",
            ),
          ),
          const _Heading('AI assistant'),
          Text(
            context.t(
              "When you send a message to the AI assistant, our server passes it to an AI provider, OpenAI or Google (Gemini), to work out the reply. Sent with it are up to the last 12 messages of that assistant conversation (which can include information from your company's records), your role, your user and team ID numbers, and the name of the screen.",
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t(
              'Anything you type is included, such as customer names or phone numbers. We keep your assistant requests and replies, and delete them if your account is deleted.',
            ),
          ),
          const _Heading('What we do not do'),
          const _Bullet('No advertising SDK and no ad identifiers.'),
          const _Bullet('No third-party analytics SDK.'),
          const _Bullet('No location tracking.'),
          const _Bullet('We do not sell your data.'),
          const _Heading('Sub-processors'),
          Text(
            context.t(
              'We use these services only for the features that need them. Our servers contact them, and apart from voice calls the mobile app talks only to the Perioxia API over HTTPS:',
            ),
          ),
          const SizedBox(height: 8),
          const _Bullet('Razorpay — payments.'),
          const _Bullet('Gupshup — WhatsApp messaging.'),
          const _Bullet(
            'Google and Microsoft — optional mailbox and calendar connections you authorise.',
          ),
          const _Bullet(
            'OpenAI or Google (Gemini) — the AI assistant, when you use it.',
          ),
          const _Bullet(
            'Cloudflare and Google — connection setup for voice calls.',
          ),
          const _Heading('Your rights'),
          Text(
            context.t(
              "Data is encrypted in transit. Your company can enable two-factor authentication. To review data retention, export, or deletion, signed-in administrators can use account privacy settings, in line with India's DPDP Act.",
            ),
          ),
          if (canAccess('/settings/privacy', role))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push('/settings/privacy'),
                child: Text(context.t('Account privacy settings')),
              ),
            ),
          const _Heading('Contact'),
          Text(context.t('Questions about this policy:')),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () =>
                  launchUrl(Uri(scheme: 'mailto', path: _privacyEmail)),
              child: const Text(_privacyEmail),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the product is, from the web landing page.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(authProvider).status == AuthStatus.authenticated;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PublicScaffold(
      title: context.t('About'),
      actions: [
        IconButton(
          tooltip: context.t(
            dark ? 'Switch to light mode' : 'Switch to dark mode',
          ),
          onPressed: () => ref
              .read(themeModeProvider.notifier)
              .select(dark ? ThemeMode.light : ThemeMode.dark),
          icon: Icon(dark ? Icons.light_mode : Icons.dark_mode),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            context.t('A WhatsApp ping becomes a paid GST invoice.'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            context.t(
              'The lead, the quote, the tax lines, and the Razorpay link stay on one job. Fourteen days on the full product.',
            ),
          ),
          Text(
            '${AppConstants.appName} ${AppConstants.appVersion}',
            style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
          ),
          const _Heading('Four stops. Same job.'),
          const _Titled(
            'Capture',
            'A website form, widget, email, or WhatsApp message lands as a lead, with its source and history attached.',
          ),
          const _Titled(
            'Follow up',
            'Cadence reminders, and Gmail or Outlook sent from the record, so the next step is not something you have to remember.',
          ),
          const _Titled(
            'Quote',
            'Price it from a book, write the GST lines, and send a link the customer uses to accept.',
          ),
          const _Titled(
            'Get paid',
            'The accepted quote becomes a sales order, then a GST invoice they can pay on Razorpay.',
          ),
          const _Heading('Who it is for'),
          const _Titled(
            'Contractors',
            'A WhatsApp inquiry becomes a deal with a follow-up date. The quote is accepted, and the GST invoice goes out the same afternoon.',
          ),
          const _Titled(
            'Clinics and shops',
            'Walk-ins and form fills land on one board. The floor team can switch the sales screens to Hindi.',
          ),
          const _Titled(
            'Agencies',
            'Mailbox on the record, a shared booking page, and a pipeline that does not live in a founder’s head.',
          ),
          const _Heading('On the trial, from day one.'),
          Text(
            context.t(
              'No feature gates for fourteen days. Run one real job through it, then decide.',
            ),
            style: TextStyle(color: context.desk.textSecondary),
          ),
          const SizedBox(height: 12),
          const _Titled(
            'Pipeline',
            'Leads and deals on one board, with due-today, rotting, and next-activity nags so open work does not go quiet.',
          ),
          const _Titled(
            'WhatsApp',
            'Send templates, log inbound replies, and run reminder cadences from the lead. No second inbox.',
          ),
          const _Titled(
            'GST invoices',
            'CGST/SGST or IGST on the invoice, a PDF download, and a pay link when Razorpay is connected.',
          ),
          const _Titled(
            'Quote to cash',
            'Accept a quote, raise a sales order, then invoice and deduct stock. One chain.',
          ),
          const _Titled(
            'Mailbox',
            'Send and log Gmail or Outlook on the record. Push meetings to Google or Microsoft Calendar. Public booking page.',
          ),
          const _Titled(
            'Hindi',
            'Switch the board, leads, and invoices to Hindi from the sidebar. English stays the default.',
          ),
          const _Heading('One plan. The whole book.'),
          Text(
            context.t(
              'Start free. Pick a paid plan only after a real job has gone from ping to paid invoice.',
            ),
            style: TextStyle(color: context.desk.textSecondary),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.t('Trial copy'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: context.desk.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 8,
                    children: [
                      Text(
                        '₹0',
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          context.t('for 14 days'),
                          style: TextStyle(color: context.desk.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const _Bullet('Unlimited leads, deals, and pipeline stages'),
                  const _Bullet(
                    'WhatsApp templates, inbound logging, and cadences',
                  ),
                  const _Bullet('Quotes, sales orders, and GST invoices'),
                  const _Bullet('Gmail or Outlook, and a shared booking page'),
                  const _Bullet('Hindi on the sales screens'),
                  const _Bullet(
                    'Razorpay payment links when you connect an account',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.t('No card required'),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.desk.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const _Heading('Before you start.'),
          for (final (question, answer) in const [
            (
              'Do I need a GST number to use this?',
              'No. You can run leads, quotes, and the pipeline without one. Add your GSTIN when you are ready to raise GST invoices — CGST/SGST or IGST lines follow the customer’s state.',
            ),
            (
              'Does WhatsApp need a separate business account?',
              'You connect your existing WhatsApp Business number. Templates, inbound replies, and reminder cadences run from the same lead record.',
            ),
            (
              'Can I switch parts of the CRM to Hindi?',
              'Yes. The board, leads, and invoices can be switched to Hindi from the sidebar, per person. English stays the default until someone switches.',
            ),
            (
              'What happens after the 14-day trial?',
              'Start a paid plan and the pipeline stays as it is, or export your leads and invoices. Nothing is charged until you pick a plan.',
            ),
            (
              'Is Razorpay required to send invoices?',
              'No. You can send a GST invoice as a PDF without it. Connect Razorpay when you want the customer to pay from the same link.',
            ),
          ])
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 12),
              title: Text(context.t(question)),
              children: [Text(context.t(answer))],
            ),
          const SizedBox(height: 16),
          if (!signedIn) ...[
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () => context.go('/signup'),
              child: Text(context.t('Start 14-day trial')),
            ),
            TextButton(
              onPressed: () => context.go('/login'),
              child: Text(context.t('Sign in')),
            ),
          ],
          TextButton(
            onPressed: () => context.push('/privacy'),
            child: Text(context.t('Privacy Policy')),
          ),
        ],
      ),
    );
  }
}
