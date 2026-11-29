/// Policy for a rewarded-ad load that may arrive after a timeout.
///
/// Kept free of the Mobile Ads SDK so tests can cover the late-load path
/// without constructing a [RewardedAd].
void settleTimedLoad<T>({
  required bool timedOut,
  required T value,
  required void Function(T value) deliver,
  required void Function(T value) discard,
}) {
  if (timedOut) {
    discard(value);
    return;
  }
  deliver(value);
}
