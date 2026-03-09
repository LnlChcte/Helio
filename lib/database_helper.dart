import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'helio_users.db');
    return await openDatabase(
      path,
      version: 2, 
      onCreate: (db, version) {
        return db.execute(
          'CREATE TABLE users(id INTEGER PRIMARY KEY AUTOINCREMENT, fullname TEXT, username TEXT, password TEXT, email TEXT, helmetId TEXT)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) {
        if (oldVersion < 2) {
          db.execute('ALTER TABLE users ADD COLUMN fullname TEXT');
        }
      },
    );
  }

  // Register New User - Now includes Full Name
  Future<int> registerUser(String fullname, String username, String password, String email, String helmetId) async {
    final db = await database;
    return await db.insert('users', {
      'fullname': fullname,
      'username': username,
      'password': password,
      'email': email,
      'helmetId': helmetId,
    });
  }

  // Check Login Credentials
  Future<bool> checkLogin(String username, String password) async {
    final db = await database;
    List<Map<String, dynamic>> result = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [username, password],
    );
    return result.isNotEmpty;
  }

  /// --- FORGOT PASSWORD RECOVERY LOGIC ---
  Future<String?> getPasswordByEmail(String email) async {
    final db = await database;
    List<Map<String, dynamic>> result = await db.query(
      'users',
      columns: ['password'],
      where: 'email = ?',
      whereArgs: [email.trim()],
    );

    if (result.isNotEmpty) {
      return result.first['password'] as String;
    }
    return null;
  }
}