import 'dart:js_interop';

// implemented in web/steps.js
@JS('petSteps.start')
external JSPromise<JSBoolean> _start();
@JS('petSteps.stop')
external void _stop();
@JS('petSteps.steps')
external JSNumber _steps();
@JS('petSteps.cadence')
external JSNumber _cadence();

const stepsSupported = true;

Future<bool> startSteps() async => (await _start().toDart).toDart;
void stopSteps() => _stop();
int sensorSteps() => _steps().toDartInt;
int cadence() => _cadence().toDartInt;
