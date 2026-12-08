import 'dart:async';
import 'dart:html' as html;

/// Fires [onVisible] when the tab becomes visible again (web tab reopen / focus).
///
/// Flutter's [AppLifecycleState.resumed] is unreliable on web; this covers
/// refresh-on-resume for browser tabs.
///
/// Accepts sync or async callbacks; async errors are swallowed here so a failed
/// silent refresh cannot surface as an unhandled Future from the DOM listener.
void Function() subscribeWebVisibilityResume(
  FutureOr<void> Function() onVisible,
) {
  void listener(html.Event _) {
    if (html.document.visibilityState != 'visible') return;
    // ignore: discarded_futures
    Future.sync(onVisible).catchError((_) {});
  }

  html.document.addEventListener('visibilitychange', listener);
  return () => html.document.removeEventListener('visibilitychange', listener);
}
