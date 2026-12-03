import 'package:flutter/foundation.dart';

/// A booked shoot changes My Tasks > Shoots. The shell keeps that tab built
/// after its first open, so the booking screen tells it to read again.
final ValueNotifier<int> socialShootsChanged = ValueNotifier<int>(0);

void announceSocialShootBooked() => socialShootsChanged.value++;
