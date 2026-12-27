import 'package:flutter/widgets.dart';

/// Sends the system back button to the app below [root], and to no other.
///
/// Flutter offers it to every app in the tree in turn, visible or not. Ends
/// with whether the app had something to close.
Future<bool> goBackIn(BuildContext root) async {
  BackButtonDispatcher? router;
  NavigatorState? navigator;
  void find(Element element) {
    if (router != null) return;
    final widget = element.widget;
    if (widget is Router && widget.backButtonDispatcher != null) {
      router = widget.backButtonDispatcher;
      return;
    }
    if (element is StatefulElement && element.state is NavigatorState) {
      navigator ??= element.state as NavigatorState;
    }
    element.visitChildren(find);
  }

  root.visitChildElements(find);
  // A router answers for the navigators around it, such as chat's app lock.
  if (router != null) return router!.invokeCallback(Future.value(false));
  return await navigator?.maybePop() ?? false;
}
