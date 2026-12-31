import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells where in the app a notification that was tapped leads.
abstract interface class Places {
  /// A notification asked for a place in the app, which [takePlace] gives.
  Stream<void> get opened;

  Future<String?> takePlace();
}

/// The part of the app that Android keeps running while the app itself is
/// closed: its notifications. `PhoneBridge.kt` is the other end.
class Phone implements Places {
  Phone() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'tapped':
          _tapped.add(null);
        case 'opened':
          _opened.add(null);
      }
    });
  }

  static const _channel = MethodChannel('habeat/phone');

  final _tapped = StreamController<void>.broadcast();
  final _opened = StreamController<void>.broadcast();

  /// A button on a notification was used while the app was open.
  Stream<void> get tapped => _tapped.stream;

  @override
  Stream<void> get opened => _opened.stream;

  Future<T?> call<T>(String method, [Object? arguments]) =>
      _channel.invokeMethod<T>(method, arguments);

  @override
  Future<String?> takePlace() => call('takePlace');
}

/// Null where there is no such part, as on iPhone and in tests.
final phoneProvider = Provider<Phone?>((ref) => null);

/// Null where nothing sends notifications, as in tests.
final placesProvider = Provider<Places?>((ref) => ref.watch(phoneProvider));
