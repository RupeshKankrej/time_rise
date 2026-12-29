import 'package:flutter/widgets.dart';

/// Android's and Material's own line between phones and tablets.
bool isTabletSize(Size size) => size.shortestSide >= 600;

bool isTablet(BuildContext context) => isTabletSize(MediaQuery.sizeOf(context));

/// What to call the thing in the user's hands.
String deviceName(BuildContext context) =>
    isTablet(context) ? 'tablet' : 'phone';
