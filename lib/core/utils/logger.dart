import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/failure.dart';

enum LogLevel { debug, info, warning, error }

/// Lightweight structured logger used across the HR system.
void log(
  String message, {
  LogLevel level = LogLevel.info,
  Map<String, Object?> context = const {},
}) {
  final line = '[HR][${level.name.toUpperCase()}] $message'
      '${context.isEmpty ? '' : ' $context'}';
  if (kDebugMode) {
    dev.log(line, name: 'hr_withfirebase');
  }
}

/// [ProviderObserver] registered on the root [ProviderScope] to log
/// state mutations for debugging.
final class StateLoggerObserver extends ProviderObserver {
  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) {
    log(
      'provider updated',
      level: LogLevel.debug,
      context: {'provider': context.provider.name ?? 'anonymous'},
    );
  }

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    log(
      'provider failed',
      level: LogLevel.error,
      context: {
        'provider': context.provider.name ?? 'anonymous',
        'error': error is Failure ? '${error.code}: ${error.message}' : error,
      },
    );
  }
}
