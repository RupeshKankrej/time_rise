class TimeHelper {
  /// Seconds left, counting a started second as whole: a one minute timer
  /// opens on 01:00 and reaches 00 exactly when it ends.
  static Duration roundUp(Duration duration) =>
      Duration(seconds: (duration.inMilliseconds / 1000).ceil());

  /// One line per unit: hours only when there are any, then minutes, seconds.
  static List<String> rows(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return [
      if (duration.inHours > 0) twoDigits(duration.inHours),
      twoDigits(duration.inMinutes.remainder(60)),
      twoDigits(duration.inSeconds.remainder(60)),
    ];
  }

  /// For screen readers: "1 hour 5 minutes".
  static String spoken(Duration duration) {
    String unit(int n, String name) => '$n $name${n == 1 ? '' : 's'}';
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60);
    final s = duration.inSeconds.remainder(60);
    return [
      if (h > 0) unit(h, 'hour'),
      if (m > 0) unit(m, 'minute'),
      if (s > 0 || (h == 0 && m == 0)) unit(s, 'second'),
    ].join(' ');
  }
}
