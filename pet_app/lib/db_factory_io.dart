import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

DatabaseFactory get platformFactory => databaseFactory;

Future<String> databasePath() async => p.join(await getDatabasesPath(), 'pet.db');
