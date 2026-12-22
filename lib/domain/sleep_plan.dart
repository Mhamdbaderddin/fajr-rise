/// The moment to be asleep in order to get [target] sleep before [wakeAt].
///
/// Both values are instants, so nights with a clock change stay correct.
DateTime recommendedBedtime(DateTime wakeAt, Duration target) =>
    wakeAt.subtract(target);

/// The bedtime to aim for tonight when moving gradually towards [goal].
///
/// [usual] is the user's usual bedtime tonight. The result moves at most
/// [step] from it, in either direction, and never passes the goal.
DateTime gradualBedtime({
  required DateTime usual,
  required DateTime goal,
  Duration step = const Duration(minutes: 15),
}) {
  if (step < const Duration(minutes: 15) ||
      step > const Duration(minutes: 30)) {
    throw ArgumentError.value(step, 'step', 'must be 15 to 30 minutes');
  }
  final gap = goal.difference(usual);
  if (gap.abs() <= step) return goal;
  return gap.isNegative ? usual.subtract(step) : usual.add(step);
}
