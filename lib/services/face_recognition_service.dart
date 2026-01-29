import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class EmbeddingResult {
  final List<double>? embedding;
  final String? error;
  EmbeddingResult({this.embedding, this.error});
  bool get success => embedding != null;
}

class FaceRecognitionService {
  Interpreter? _interpreter;
  String? lastError;

  static const int inputSize = 112;
  static const double threshold = 1.0;

  bool get isInitialized => _interpreter != null;

  Future<bool> initialize() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/models/mobilefacenet.tflite');
      print('TFLite model loaded successfully');
      return true;
    } catch (e) {
      print('Failed to load TFLite model: $e');
      _interpreter = null;
      return false;
    }
  }

  EmbeddingResult getEmbeddingFromFile(String imagePath, Face face) {
    if (_interpreter == null) {
      lastError = 'Interpreter não inicializado';
      return EmbeddingResult(error: lastError);
    }

    try {
      final bytes = File(imagePath).readAsBytesSync();

      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        lastError = 'Falha ao decodificar imagem';
        return EmbeddingResult(error: lastError);
      }

      final result = _processImage(decoded, face);
      if (result == null) {
        return EmbeddingResult(error: lastError ?? 'Erro desconhecido');
      }
      return EmbeddingResult(embedding: result);
    } catch (e) {
      lastError = 'Erro: $e';
      return EmbeddingResult(error: lastError);
    }
  }

  List<double>? _processImage(img.Image image, Face face) {
    try {
      final rect = face.boundingBox;

      final x = rect.left.toInt().clamp(0, image.width - 1);
      final y = rect.top.toInt().clamp(0, image.height - 1);
      final w = rect.width.toInt().clamp(1, image.width - x);
      final h = rect.height.toInt().clamp(1, image.height - y);

      final cropped = img.copyCrop(image, x: x, y: y, width: w, height: h);
      final resized = img.copyResize(cropped, width: inputSize, height: inputSize);

      // Create input tensor as Float32List
      final input = Float32List(1 * inputSize * inputSize * 3);
      int idx = 0;
      for (int py = 0; py < inputSize; py++) {
        for (int px = 0; px < inputSize; px++) {
          final pixel = resized.getPixel(px, py);
          input[idx++] = (pixel.r.toDouble() - 127.5) / 127.5;
          input[idx++] = (pixel.g.toDouble() - 127.5) / 127.5;
          input[idx++] = (pixel.b.toDouble() - 127.5) / 127.5;
        }
      }

      // Reshape input to [1, 112, 112, 3]
      final inputTensor = input.reshape([1, inputSize, inputSize, 3]);

      // Get output shape info
      final outputTensor = _interpreter!.getOutputTensor(0);
      final outputSize = outputTensor.shape[1];
      final output = List.generate(1, (_) => List.filled(outputSize, 0.0));

      _interpreter!.run(inputTensor, output);

      // Return output as List<double>
      return List<double>.from(output[0]);
    } catch (e) {
      lastError = 'Processamento: $e';
      return null;
    }
  }

  double euclideanDistance(List<double> a, List<double> b) {
    double sum = 0;
    for (int i = 0; i < a.length && i < b.length; i++) {
      final diff = a[i] - b[i];
      sum += diff * diff;
    }
    return sqrt(sum);
  }

  bool compareFaces(List<double> a, List<double> b) {
    return euclideanDistance(a, b) < threshold;
  }

  String? findMatch(
    List<double> embedding,
    Map<String, List<double>> storedFaces,
  ) {
    double minDistance = double.infinity;
    String? bestMatch;

    for (final entry in storedFaces.entries) {
      final distance = euclideanDistance(embedding, entry.value);
      if (distance < minDistance) {
        minDistance = distance;
        bestMatch = entry.key;
      }
    }

    return (minDistance < threshold) ? bestMatch : null;
  }

  void dispose() {
    _interpreter?.close();
  }
}
