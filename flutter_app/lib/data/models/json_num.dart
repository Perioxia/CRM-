/// The API sends money as decimal strings and ratios as numbers.
num? parseNum(Object? raw) => switch (raw) {
  num n => n,
  String s => num.tryParse(s),
  _ => null,
};

int? parseInt(Object? raw) => parseNum(raw)?.toInt();
