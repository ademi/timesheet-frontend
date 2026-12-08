import 'dart:async';

/// No-op on non-web platforms.
void Function() subscribeWebVisibilityResume(
  FutureOr<void> Function() onVisible,
) {
  return () {};
}
