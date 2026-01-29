import 'package:hive_flutter/hive_flutter.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._();
  DatabaseService._();

  late Box _faceBox;

  Future<void> init() async {
    _faceBox = await Hive.openBox('faces');
  }

  Future<void> saveFaceEmbedding(String userName, List<double> embedding) async {
    await _faceBox.put(userName, embedding);
  }

  List<double>? getFaceEmbedding(String userName) {
    final data = _faceBox.get(userName);
    if (data == null) return null;
    return List<double>.from(data);
  }

  Map<String, List<double>> getAllFaces() {
    final Map<String, List<double>> faces = {};
    for (final key in _faceBox.keys) {
      final data = _faceBox.get(key);
      if (data != null) {
        faces[key.toString()] = List<double>.from(data);
      }
    }
    return faces;
  }

  List<String> getRegisteredUsers() {
    return _faceBox.keys.cast<String>().toList();
  }

  bool hasRegisteredFaces() => _faceBox.isNotEmpty;

  Future<void> deleteFace(String userName) async {
    await _faceBox.delete(userName);
  }

  Future<void> deleteAll() async {
    await _faceBox.clear();
  }
}
