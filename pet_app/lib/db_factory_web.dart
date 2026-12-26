import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

// Sem web worker: funciona em mais browsers de telemóvel.
DatabaseFactory get platformFactory => databaseFactoryFfiWebNoWebWorker;

Future<String> databasePath() async => 'pet.db';
