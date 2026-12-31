import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';

/// Search box that reports the trimmed text once typing pauses.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.onChanged,
    this.hint = 'Search',
    this.initialValue = '',
    this.debounce = const Duration(milliseconds: 350),
  });

  final ValueChanged<String> onChanged;

  /// English source string; translated here.
  final String hint;
  final String initialValue;
  final Duration debounce;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _text = TextEditingController(text: widget.initialValue);
  late String _reported = widget.initialValue.trim();
  Timer? _timer;

  void _changed(String value) {
    setState(() {});
    _timer?.cancel();
    _timer = Timer(widget.debounce, () => _report(value));
  }

  void _report(String value) {
    _timer?.cancel();
    final query = value.trim();
    if (query == _reported) return;
    _reported = query;
    widget.onChanged(query);
  }

  void _clear() {
    _text.clear();
    setState(() {});
    _report('');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _text,
      textInputAction: TextInputAction.search,
      onChanged: _changed,
      onSubmitted: _report,
      decoration: InputDecoration(
        hintText: context.t(widget.hint),
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: context.t('Clear search'),
                icon: const Icon(Icons.close, size: 20),
                onPressed: _clear,
              ),
      ),
    );
  }
}
