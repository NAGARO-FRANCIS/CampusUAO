import 'package:intl/intl.dart';

final DateFormat _dateTimeFormat = DateFormat('d MMMM y, HH:mm', 'fr_FR');

String frenchDateTime(DateTime date) => _dateTimeFormat.format(date.toLocal());

String frenchDay(DateTime date) =>
    DateFormat('EEEE d MMMM y', 'fr_FR').format(date);

String frenchDayFromIso(String date) => frenchDay(DateTime.parse(date));

String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String normalize(String value) {
  const replacements = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'ô': 'o',
    'ö': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ÿ': 'y',
  };
  final normalized = value.trim().toLowerCase();
  return normalized.split('').map((character) {
    return replacements[character] ?? character;
  }).join();
}
