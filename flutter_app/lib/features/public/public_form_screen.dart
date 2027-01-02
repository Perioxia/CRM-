import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/public/public_repository.dart';
import 'package:perioxia_crm/features/public/public_scaffold.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';

typedef _Field = ({
  String key,
  String label,
  bool required,
  int lines,
  TextInputType? keyboard,
  Iterable<String>? autofill,
});

_Field _field(
  String key,
  String label, {
  bool required = false,
  int lines = 1,
  TextInputType? keyboard,
  Iterable<String>? autofill,
}) => (
  key: key,
  label: label,
  required: required,
  lines: lines,
  keyboard: keyboard,
  autofill: autofill,
);

final _name = _field(
  'name',
  'Name',
  required: true,
  autofill: const [AutofillHints.name],
);
final _phone = _field(
  'phone',
  'Phone',
  keyboard: TextInputType.phone,
  autofill: const [AutofillHints.telephoneNumber],
);

_Field _email({bool required = false}) => _field(
  'email',
  'Email',
  required: required,
  keyboard: TextInputType.emailAddress,
  autofill: const [AutofillHints.email],
);

/// The fields and wording of one of the web app's four public forms.
typedef _Spec = ({
  List<_Field> fields,
  String headline,
  String button,
  String? deadTitle,
  String dead,
  String? doneTitle,
  String done,
  String invalid,
  String tooMany,
  String failed,
});

_Spec _specOf(PublicFormKind kind) => switch (kind) {
  PublicFormKind.lead => (
    fields: [
      _name,
      _phone,
      _email(),
      _field('company', 'Company'),
      _field('service_type', 'Service type'),
      _field('notes', 'Notes', lines: 3),
    ],
    headline: 'Get a quote',
    button: 'Submit',
    deadTitle: 'Link not available',
    dead: 'This form is invalid or no longer accepting submissions.',
    doneTitle: 'Thanks',
    done: 'We received your details and will be in touch.',
    invalid: 'Please enter your name and a phone number or email.',
    tooMany: 'Too many submissions. Please try again later.',
    failed: 'Could not send. Please try again.',
  ),
  PublicFormKind.widget => (
    fields: [_name, _phone, _email(), _field('message', 'Message', lines: 3)],
    headline: 'How can we help?',
    button: 'Send',
    deadTitle: 'Widget unavailable',
    dead: 'This chat form is not accepting messages.',
    doneTitle: 'Thanks',
    done: 'We received your message and will be in touch.',
    invalid: 'Enter your name and a phone number or email.',
    tooMany: 'Too many messages. Please try again later.',
    failed: 'Could not send. Please try again.',
  ),
  PublicFormKind.support => (
    fields: [
      _name,
      _email(required: true),
      _field('subject', 'Subject', required: true),
      _field('body', 'Message', required: true, lines: 4),
    ],
    headline: 'Request support',
    button: 'Submit',
    deadTitle: null,
    dead: 'This form is not available.',
    doneTitle: null,
    done: 'Thanks. We received your request.',
    invalid: 'Please enter your name, email, subject, and message.',
    tooMany: 'Too many submissions. Please try again later.',
    failed: 'Could not send. Please try again.',
  ),
  PublicFormKind.booking => (
    fields: [_name, _email(required: true)],
    headline: 'Book a meeting',
    button: 'Book meeting',
    deadTitle: null,
    dead: 'This booking page is not available.',
    doneTitle: null,
    done: 'Thanks. Your meeting is booked.',
    invalid: 'Please enter your name, email, and a future time.',
    tooMany: 'Too many submissions. Please try again later.',
    failed: 'Could not book. Please try again.',
  ),
};

/// `/f`, `/w`, `/c` and `/book`: a form a company gives its customers.
class PublicFormScreen extends ConsumerStatefulWidget {
  const PublicFormScreen({super.key, required this.kind, required this.slug});

  final PublicFormKind kind;
  final String slug;

  @override
  ConsumerState<PublicFormScreen> createState() => _PublicFormState();
}

class _PublicFormState extends ConsumerState<PublicFormScreen> {
  final _form = GlobalKey<FormState>();
  final _values = <String, TextEditingController>{};
  late final _spec = _specOf(widget.kind);
  DateTime? _startsAt;
  String? _error;
  bool _busy = false;
  bool _done = false;
  String? _managePath;

  bool get _booking => widget.kind == PublicFormKind.booking;

  TextEditingController _controller(String key) =>
      _values.putIfAbsent(key, TextEditingController.new);

  @override
  void dispose() {
    for (final controller in _values.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _startsAt ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _startsAt ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null || !mounted) return;
    setState(
      () => _startsAt = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_booking && _startsAt == null) {
      setState(() => _error = 'Please pick a date and time.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final managePath = await ref.read(publicRepositoryProvider).submit(
        widget.kind,
        widget.slug,
        {
          for (final field in _spec.fields)
            field.key: _controller(field.key).text.trim(),
          if (_booking) 'starts_at': _startsAt!.toUtc().toIso8601String(),
        },
      );
      if (mounted) {
        setState(() {
          _done = true;
          _managePath = managePath;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = submitError(
          error,
          invalid: _spec.invalid,
          tooMany: _spec.tooMany,
          fallback: _spec.failed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = publicFormProvider((widget.kind, widget.slug));
    final info = ref.watch(provider);
    return PublicScaffold(
      title: info.when(
        data: (value) => value.companyName ?? '',
        loading: () => '',
        error: (_, _) => '',
      ),
      child: info.when(
        loading: () => const AppLoadingIndicator(),
        error: (error, _) => isDeadLink(error)
            ? PublicMessage(title: _spec.deadTitle, message: _spec.dead)
            : PublicLoadError(
                error: error,
                onRetry: () => ref.invalidate(provider),
              ),
        data: (value) => !_done
            ? _fields(context, value)
            : Column(
                children: [
                  Expanded(
                    child: PublicMessage(
                      title: _spec.doneTitle,
                      message: _spec.done,
                    ),
                  ),
                  if (_managePath case final path?)
                    TextButton(
                      onPressed: () => context.push(path),
                      child: Text(context.t('Change or cancel it')),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _fields(BuildContext context, PublicFormInfo info) {
    final headline = info.headline;
    final host = info.hostName;
    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The server's own headline is shown as written.
              Text(
                _booking && host != null
                    ? context.t('Book a meeting with {name}', {'name': host})
                    : headline == null || headline.isEmpty
                    ? context.t(_spec.headline)
                    : headline,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (info.durationMinutes != null)
                Text(
                  context.t('{count} minutes', {'count': info.durationMinutes}),
                  style: TextStyle(color: context.desk.textSecondary),
                ),
              const SizedBox(height: 16),
              for (final field in _spec.fields) ...[
                TextFormField(
                  controller: _controller(field.key),
                  keyboardType: field.lines > 1
                      ? TextInputType.multiline
                      : field.keyboard,
                  minLines: field.lines,
                  maxLines: field.lines > 1 ? 8 : 1,
                  autofillHints: field.autofill,
                  decoration: InputDecoration(
                    labelText:
                        '${context.t(field.label)}${field.required ? ' *' : ''}',
                  ),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (field.required && text.isEmpty) {
                      return context.t('Required');
                    }
                    if (field.key == 'email' &&
                        text.isNotEmpty &&
                        !text.contains('@')) {
                      return context.t('Enter a valid email');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (_booking) ...[
                OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    _startsAt == null
                        ? '${context.t('Date and time')} *'
                        : formatDateTime(_startsAt),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    context.t(_error!),
                    style: TextStyle(color: context.desk.error),
                  ),
                ),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.t(_spec.button)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
