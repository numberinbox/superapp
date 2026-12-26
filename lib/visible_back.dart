import 'package:flutter/widgets.dart';

/// Sends the system back button to the app below [root], and to no other.
///
/// Flutter offers it to every app in the tree in turn, visible or not. Ends
/// with whether the app had something to close.
Future<bool> goBackIn(BuildContext root) async {
  Future<bool> Function()? back;
  void find(Element element) {
    if (back != null) return;
    final widget = element.widget;
    if (widget is Router && widget.backButtonDispatcher != null) {
      final dispatcher = widget.backButtonDispatcher!;
      back = () => dispatcher.invokeCallback(Future.value(false));
    } else if (element is StatefulElement && element.state is NavigatorState) {
      back = (element.state as NavigatorState).maybePop;
    } else {
      element.visitChildren(find);
    }
  }

  root.visitChildElements(find);
  return await back?.call() ?? false;
}
