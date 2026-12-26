/// Turns GPS fixes into walked, run and cycled kilometres.
library;

import 'dart:math';

double _metres(double lat1, double lon1, double lat2, double lon2) {
  const radius = 6371000.0;
  double rad(double d) => d * pi / 180;
  final a = pow(sin(rad(lat2 - lat1) / 2), 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(rad(lon2 - lon1) / 2), 2);
  return 2 * radius * asin(sqrt(a));
}

class GpsTracker {
  GpsTracker([this.mode = 'auto']);

  /// 'auto', 'walk', 'run' or 'bike'
  final String mode;
  final Map<String, double> km = {'walk': 0, 'run': 0, 'bike': 0};
  final List<double> _speeds = [];
  double speed = 0; // km/h
  String status = 'Waiting for GPS...';

  double? _lat, _lon;
  DateTime? _time;

  double get total => km.values.fold(0.0, (a, b) => a + b);

  void _anchor(double lat, double lon, DateTime time) {
    _lat = lat;
    _lon = lon;
    _time = time;
  }

  void add(double lat, double lon, double accuracy, DateTime time) {
    if (accuracy > 30) {
      status = 'Weak GPS signal';
      return;
    }
    if (_time == null) {
      _anchor(lat, lon, time);
      status = 'GPS ready. Start moving!';
      return;
    }
    final seconds = time.difference(_time!).inMilliseconds / 1000;
    if (seconds <= 0) return;
    // after a long gap (app in the background) we cannot know the route
    if (seconds > 60) {
      _anchor(lat, lon, time);
      return;
    }
    final metres = _metres(_lat!, _lon!, lat, lon);
    if (metres < max(5.0, accuracy * 0.5)) {
      // ignore jitter while standing still
      if (seconds > 20) {
        _anchor(lat, lon, time);
        speed = 0;
        _speeds.clear();
        status = 'Standing still';
      }
      return;
    }
    final now = metres / seconds * 3.6;
    _anchor(lat, lon, time);
    if (now > 45) {
      status = 'Too fast: vehicle not counted';
      _speeds.clear();
      return;
    }
    _speeds.add(now);
    if (_speeds.length > 3) _speeds.removeAt(0);
    speed = _speeds.reduce((a, b) => a + b) / _speeds.length;

    var type = mode;
    if (mode == 'auto') type = speed < 7 ? 'walk' : (speed < 14 ? 'run' : 'bike');
    final limit = type == 'walk' ? 9 : (type == 'run' ? 25 : 45);
    if (speed > limit) {
      status = 'Too fast for this mode';
      return;
    }
    km[type] = km[type]! + metres / 1000;
    status = type == 'walk' ? 'Walking' : (type == 'run' ? 'Running' : 'Cycling');
  }
}
