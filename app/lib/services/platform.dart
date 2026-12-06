import 'package:flutter/foundation.dart';

/// The phone runs iOS. Tests can switch it with
/// `debugDefaultTargetPlatformOverride`.
bool get isIOS => defaultTargetPlatform == TargetPlatform.iOS;

/// How the phone names itself to cmux and in client ids.
String get phoneName => isIOS ? 'iPhone' : 'Android phone';
String get phoneTag => isIOS ? 'ios' : 'android';
