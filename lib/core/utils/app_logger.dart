import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// Centralised logger for the OOTD app.
///
/// Usage:
///   AppLogger.d('Debug message');
///   AppLogger.i('Info message');
///   AppLogger.w('Warning message');
///   AppLogger.e('Error message', error: e, stackTrace: st);
///
/// Debug + info logs are suppressed in release builds automatically
/// because kReleaseMode drives the log level.
class AppLogger {
  AppLogger._();

  static final Logger _logger = Logger(
    level: kReleaseMode ? Level.warning : Level.debug,
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 6,
      lineLength: 100,
      colors: false,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.none,
    ),
  );

  static void d(String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.d(message, error: error, stackTrace: stackTrace);

  static void i(String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.i(message, error: error, stackTrace: stackTrace);

  static void w(String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.w(message, error: error, stackTrace: stackTrace);

  static void e(String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.e(message, error: error, stackTrace: stackTrace);
}
