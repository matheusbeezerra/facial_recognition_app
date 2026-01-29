import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FacePainter extends CustomPainter {
  final List<Face> faces;
  final Size imageSize;
  final CameraLensDirection cameraLensDirection;
  final bool isValid;

  FacePainter({
    required this.faces,
    required this.imageSize,
    required this.cameraLensDirection,
    this.isValid = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = isValid ? Colors.green : Colors.amber;

    for (final face in faces) {
      final rect = _scaleRect(face.boundingBox, size);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(12)),
        paint,
      );
    }
  }

  Rect _scaleRect(Rect rect, Size canvasSize) {
    final scaleX = canvasSize.width / imageSize.width;
    final scaleY = canvasSize.height / imageSize.height;

    double left = rect.left * scaleX;
    double right = rect.right * scaleX;
    final top = rect.top * scaleY;
    final bottom = rect.bottom * scaleY;

    if (cameraLensDirection == CameraLensDirection.front) {
      final temp = left;
      left = canvasSize.width - right;
      right = canvasSize.width - temp;
    }

    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  bool shouldRepaint(FacePainter oldDelegate) {
    return oldDelegate.faces != faces || oldDelegate.isValid != isValid;
  }
}

class FaceOverlay extends StatelessWidget {
  final List<Face> faces;
  final Size imageSize;
  final CameraLensDirection cameraLensDirection;
  final bool isValid;

  const FaceOverlay({
    super.key,
    required this.faces,
    required this.imageSize,
    required this.cameraLensDirection,
    this.isValid = false,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: FacePainter(
        faces: faces,
        imageSize: imageSize,
        cameraLensDirection: cameraLensDirection,
        isValid: isValid,
      ),
    );
  }
}
