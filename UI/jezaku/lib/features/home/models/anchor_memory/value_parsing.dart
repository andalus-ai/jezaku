part of '../anchor_memory.dart';

double _doubleValue(Object? value, double fallback) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String && value.trim().isNotEmpty) {
    return double.tryParse(value) ?? fallback;
  }
  return fallback;
}

double? _nullableDoubleValue(Object? value) {
  if (value == null) {
    return null;
  }
  return _doubleValue(value, 0);
}

DateTime? _dateTimeValue(Object? value) {
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value)?.toUtc();
  }
  return null;
}
