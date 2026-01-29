import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

enum LivenessStep { blink, turnHead, completed }

class LivenessService {
  bool _blinkDetected = false;
  bool _headTurnDetected = false;

  bool _eyeWasClosed = false;
  bool _headWasTurned = false;
  double _baseHeadY = 0.0;
  bool _baseSet = false;

  LivenessStep get currentStep {
    if (!_blinkDetected) return LivenessStep.blink;
    if (!_headTurnDetected) return LivenessStep.turnHead;
    return LivenessStep.completed;
  }

  bool get isComplete => _blinkDetected && _headTurnDetected;

  String get instruction {
    switch (currentStep) {
      case LivenessStep.blink:
        return 'Pisque os olhos';
      case LivenessStep.turnHead:
        return 'Vire a cabeça para o lado';
      case LivenessStep.completed:
        return 'Verificação concluída!';
    }
  }

  void processFace(Face face) {
    if (isComplete) return;
    _checkBlink(face);
    if (_blinkDetected) {
      _checkHeadTurn(face);
    }
  }

  void _checkBlink(Face face) {
    if (_blinkDetected) return;

    final left = face.leftEyeOpenProbability ?? 1.0;
    final right = face.rightEyeOpenProbability ?? 1.0;

    if (left < 0.2 && right < 0.2) {
      _eyeWasClosed = true;
    }

    if (_eyeWasClosed && left > 0.75 && right > 0.75) {
      _blinkDetected = true;
    }
  }

  void _checkHeadTurn(Face face) {
    if (_headTurnDetected) return;

    final headY = face.headEulerAngleY ?? 0.0;

    if (!_baseSet) {
      _baseHeadY = headY;
      _baseSet = true;
      return;
    }

    final delta = (headY - _baseHeadY).abs();

    if (delta > 25) {
      _headWasTurned = true;
    }

    if (_headWasTurned && delta < 10) {
      _headTurnDetected = true;
    }
  }

  void reset() {
    _blinkDetected = false;
    _headTurnDetected = false;
    _eyeWasClosed = false;
    _headWasTurned = false;
    _baseHeadY = 0.0;
    _baseSet = false;
  }
}
