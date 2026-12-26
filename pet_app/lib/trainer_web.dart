import 'dart:js_interop';

// implemented in web/trainer.js
@JS('petTrainer.start')
external JSPromise<JSNumber> _start(JSString exercise);

const cameraSupported = true;

Future<int> countReps(String exercise) async => (await _start(exercise.toJS).toDart).toDartInt;
