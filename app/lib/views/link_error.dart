/// How long a terminal keeps showing its last screen, without an error, while
/// refreshes fail for lack of an answer: on a slow, flaky connection most
/// failures are a hiccup the next refresh gets past.
const linkErrorGrace = Duration(seconds: 10);

/// Whether a failed refresh shows its error now. An answer from the bridge
/// ([status] set: cmux not running, the tab gone...) shows at once, and so
/// does any failure before there is a screen to keep showing; no answer at
/// all shows once refreshes have failed since [failingSince] for
/// [linkErrorGrace].
bool showRefreshError({
  required int? status,
  required bool hasScreen,
  required DateTime failingSince,
  required DateTime now,
}) =>
    status != null ||
    !hasScreen ||
    now.difference(failingSince) >= linkErrorGrace;
