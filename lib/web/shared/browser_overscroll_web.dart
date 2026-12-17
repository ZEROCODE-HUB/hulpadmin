import 'package:web/web.dart' as web;

void setHorizontalBrowserOverscrollBlocked(bool blocked) {
  final root = web.document.documentElement as web.HTMLHtmlElement?;
  final style = root?.style;
  if (blocked) {
    // Flutter scrolls the table on its canvas. Block history swipes at the
    // document viewport, where the browser handles overscroll.
    style?.setProperty('overscroll-behavior-x', 'contain');
  } else {
    style?.removeProperty('overscroll-behavior-x');
  }
}
