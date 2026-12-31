import 'dart:convert';
import 'dart:io';

/// A trimmed copy of a captured backend response.
Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/sales/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;
