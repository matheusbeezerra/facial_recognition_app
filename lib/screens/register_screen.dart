import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../main.dart';
import '../services/database_service.dart';
import '../services/face_detector_service.dart';
import '../services/face_recognition_service.dart';
import '../widgets/camera_view.dart';
import '../widgets/face_painter.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _faceDetector = FaceDetectorService();
  final _faceRecognition = FaceRecognitionService();

  CameraController? _cameraController;
  List<Face> _faces = [];
  bool _isProcessing = false;
  bool _isRegistering = false;
  String _status = 'Posicione seu rosto no centro';
  bool _faceInPosition = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
    _faceRecognition.initialize();
  }

  Future<void> _initCamera() async {
    final frontCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _cameraController = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );

    await _cameraController!.initialize();
    if (mounted) setState(() {});

    _cameraController!.startImageStream(_processFrame);
  }

  Future<void> _processFrame(CameraImage image) async {
    if (_isProcessing || _isRegistering) return;
    _isProcessing = true;

    try {
      final faces = await _faceDetector.processImage(
        image,
        _cameraController!.description,
      );

      if (mounted) {
        setState(() {
          _faces = faces;
          if (faces.isEmpty) {
            _status = 'Nenhum rosto detectado';
            _faceInPosition = false;
          } else if (faces.length > 1) {
            _status = 'Apenas um rosto por vez';
            _faceInPosition = false;
          } else {
            _status = 'Rosto detectado - Pronto para registrar';
            _faceInPosition = true;
          }
        });
      }
    } catch (_) {}

    _isProcessing = false;
  }

  Future<void> _register() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showSnackBar('Digite seu nome');
      return;
    }

    if (!_faceInPosition) {
      _showSnackBar('Posicione seu rosto corretamente');
      return;
    }

    setState(() {
      _isRegistering = true;
      _status = 'Registrando...';
    });

    try {
      await _cameraController?.stopImageStream();
      final picture = await _cameraController!.takePicture();

      final faces = await _faceDetector.processFilePath(picture.path);
      if (faces.isEmpty) {
        _showSnackBar('Não foi possível detectar o rosto na foto');
        await _cameraController!.startImageStream(_processFrame);
        setState(() => _isRegistering = false);
        return;
      }

      if (!_faceRecognition.isInitialized) {
        _showSnackBar(
          'Modelo de reconhecimento não carregado. '
          'Adicione o arquivo mobilefacenet.tflite em assets/models/',
        );
        await _cameraController!.startImageStream(_processFrame);
        setState(() => _isRegistering = false);
        return;
      }

      final result = _faceRecognition.getEmbeddingFromFile(
        picture.path,
        faces.first,
      );

      if (!result.success) {
        _showSnackBar(result.error ?? 'Erro ao processar o rosto');
        await _cameraController!.startImageStream(_processFrame);
        setState(() => _isRegistering = false);
        return;
      }

      final embedding = result.embedding!;

      await DatabaseService.instance.saveFaceEmbedding(name, embedding);

      if (mounted) {
        _showSnackBar('Rosto registrado com sucesso!');
        Navigator.of(context).pop();
      }
    } catch (e) {
      _showSnackBar('Erro ao registrar: $e');
      await _cameraController?.startImageStream(_processFrame);
    }

    if (mounted) setState(() => _isRegistering = false);
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _disposeCamera() async {
    try {
      if (_cameraController != null) {
        if (_cameraController!.value.isStreamingImages) {
          await _cameraController!.stopImageStream();
        }
        if (_cameraController!.value.isInitialized) {
          await _cameraController!.dispose();
        }
      }
    } catch (e) {
      // Ignora erros de dispose da câmera
    }
    _cameraController = null;
  }

  @override
  void dispose() {
    _disposeCamera();
    _faceDetector.dispose();
    _faceRecognition.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registrar Rosto'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: _cameraController == null || !_cameraController!.value.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                CameraView(controller: _cameraController!),
                if (_faces.isNotEmpty)
                  FaceOverlay(
                    faces: _faces,
                    imageSize: Size(
                      _cameraController!.value.previewSize!.height,
                      _cameraController!.value.previewSize!.width,
                    ),
                    cameraLensDirection: _cameraController!.description.lensDirection,
                    isValid: _faceInPosition,
                  ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.9),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _faceInPosition
                                ? Colors.green.withValues(alpha: 0.8)
                                : Colors.orange.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _status,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            hintText: 'Digite seu nome',
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.1),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            prefixIcon: const Icon(Icons.person),
                          ),
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed:
                                (_faceInPosition && !_isRegistering)
                                    ? _register
                                    : null,
                            icon: _isRegistering
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.face),
                            label: Text(
                              _isRegistering ? 'Registrando...' : 'Registrar Rosto',
                            ),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

