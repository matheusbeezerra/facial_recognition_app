import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FaceDetectorService {
  late final FaceDetector _faceDetector;

  FaceDetectorService() {
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        enableLandmarks: true,
        enableContours: true,
        enableTracking: true,
        performanceMode: FaceDetectorMode.fast,
        minFaceSize: 0.25,
      ),
    );
  }

  Future<List<Face>> processImage(
    CameraImage image,
    CameraDescription camera,
  ) async {
    final inputImage = _buildInputImage(image, camera);
    if (inputImage == null) return [];
    return _faceDetector.processImage(inputImage);
  }

  Future<List<Face>> processFilePath(String path) async {
    final inputImage = InputImage.fromFilePath(path);
    return _faceDetector.processImage(inputImage);
  }

  InputImage? _buildInputImage(
    CameraImage image,
    CameraDescription camera,
  ) {
    final rotation = _rotationFromCamera(camera);
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;

    final allBytes = WriteBuffer();
    for (final plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  InputImageRotation? _rotationFromCamera(CameraDescription camera) {
    return InputImageRotationValue.fromRawValue(camera.sensorOrientation);
  }

  void dispose() {
    _faceDetector.close();
  }
}
