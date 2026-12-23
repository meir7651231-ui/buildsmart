// The toast a profile screen shows when a save did NOT land.
//
// Two different failures share the stores' `false`: the old one (the web
// localStorage quota rejected a large photo) and a REFUSED save — the stored
// profile could not be read from the server first, so saving the on-screen
// blanks would have wiped it (the stores' `lastSaveRefusedUnread`). The second
// gets its own honest message, shown longer than the 2s default: it is a full
// sentence the user has to read to know what to do.

import 'package:buildsmart/widgets/toast.dart';
import 'package:flutter/material.dart';

const String kProfileUnreadSaveMsg =
    'הפרופיל עוד לא נטען מהשרת בזמן העריכה — לא נשמר. נסו שוב בעוד רגע';

const Duration kProfileUnreadToastDuration = Duration(seconds: 5);

void showProfileSaveFailedToast(
  BuildContext context, {
  required bool refusedUnread,
  required String otherwise,
}) {
  if (refusedUnread) {
    showToast(
      context,
      kProfileUnreadSaveMsg,
      duration: kProfileUnreadToastDuration,
    );
  } else {
    showToast(context, otherwise);
  }
}
