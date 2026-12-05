import 'package:intl/intl.dart';

/// Cross-cutting date formatting helpers.
final DateFormat _date = DateFormat.yMMMd();
final DateFormat _dateTime = DateFormat.yMMMd().add_Hm();

String formatDate(DateTime? date) =>
    date == null ? '—' : _date.format(date);

String formatDateTime(DateTime? date) =>
    date == null ? '—' : _dateTime.format(date);
