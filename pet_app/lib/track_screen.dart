import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'tracker.dart';

/// GPS session. Pops with the kilometres per activity when the user finishes.
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  GpsTracker _tracker = GpsTracker();
  StreamSubscription<Position>? _sub;
  String? _problem;
  bool _running = false;

  Future<void> _start() async {
    setState(() {
      _problem = null;
      _running = true;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw 'Turn on location on your phone.';
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw 'Location permission denied. Allow it in your browser or phone settings.';
      }
      if (!mounted) return;
      _sub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      ).listen(
        (p) => setState(() => _tracker.add(p.latitude, p.longitude, p.accuracy, p.timestamp)),
        onError: (Object e) => setState(() => _problem = '$e'),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _problem = '$e';
          _running = false;
        });
      }
      return;
    }
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // not every browser can keep the screen on
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('GPS adventure')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
            for (final m in const {'auto': 'Auto', 'walk': 'Walk', 'run': 'Run', 'bike': 'Bike'}.entries)
              ChoiceChip(
                label: Text(m.value),
                selected: _tracker.mode == m.key,
                onSelected: _running ? null : (_) => setState(() => _tracker = GpsTracker(m.key)),
              ),
          ]),
          const SizedBox(height: 30),
          Text(_tracker.total.toStringAsFixed(2), textAlign: TextAlign.center, style: text.displayLarge),
          const Text('km', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text('${_tracker.speed.toStringAsFixed(1)} km/h  ·  ${_tracker.status}', textAlign: TextAlign.center),
          const SizedBox(height: 20),
          Text(
            'Walk ${_tracker.km['walk']!.toStringAsFixed(2)}  ·  Run ${_tracker.km['run']!.toStringAsFixed(2)}'
            '  ·  Bike ${_tracker.km['bike']!.toStringAsFixed(2)}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 30),
          if (_problem != null) Text(_problem!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF7B7B))),
          if (!_running) FilledButton(onPressed: _start, child: const Text('Start')),
          if (_running)
            FilledButton(onPressed: () => Navigator.pop(context, _tracker.km), child: const Text('Finish and save')),
          const SizedBox(height: 16),
          const Text('Keep this screen open and the display on. The web app cannot track in the background.',
              textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8C97C4))),
        ]),
      ),
    );
  }
}
