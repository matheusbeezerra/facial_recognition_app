import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../main.dart';
import '../services/database_service.dart';
import '../services/face_detector_service.dart';
import '../services/face_recognition_service.dart';
import '../services/liveness_service.dart';
import '../widgets/camera_view.dart';
import '../widgets/face_painter.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _faceDetector = FaceDetectorService();
  final _faceRecognition = FaceRecognitionService();
  final _livenessService = LivenessService();

  CameraController? _cameraController;
  List<Face> _faces = [];
  bool _isProcessing = false;
  bool _isAuthenticating = false;
  bool _hasRegisteredFaces = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _hasRegisteredFaces = DatabaseService.instance.hasRegisteredFaces();
    await _faceRecognition.initialize();
    await _initCamera();
    if (mounted) setState(() {});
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

    if (_hasRegisteredFaces) {
      _cameraController!.startImageStream(_processFrame);
    }
  }

  Future<void> _processFrame(CameraImage image) async {
    if (_isProcessing || _isAuthenticating || _livenessService.isComplete) {
      return;
    }
    _isProcessing = true;

    try {
      final faces = await _faceDetector.processImage(
        image,
        _cameraController!.description,
      );

      if (mounted) {
        setState(() => _faces = faces);

        if (faces.length == 1) {
          _livenessService.processFace(faces.first);
          setState(() {});

          if (_livenessService.isComplete) {
            _authenticate();
          }
        }
      }
    } catch (_) {}

    _isProcessing = false;
  }

  Future<void> _authenticate() async {
    setState(() => _isAuthenticating = true);

    try {
      await _cameraController?.stopImageStream();
      final picture = await _cameraController!.takePicture();

      final faces = await _faceDetector.processFilePath(picture.path);
      if (faces.isEmpty) {
        _showError('Não foi possível detectar o rosto');
        _resetLiveness();
        return;
      }

      if (!_faceRecognition.isInitialized) {
        _showError(
          'Modelo de reconhecimento não carregado. '
          'Adicione mobilefacenet.tflite em assets/models/',
        );
        _resetLiveness();
        return;
      }

      final result = _faceRecognition.getEmbeddingFromFile(
        picture.path,
        faces.first,
      );

      if (!result.success) {
        _showError(result.error ?? 'Erro ao processar o rosto');
        _resetLiveness();
        return;
      }

      final storedFaces = DatabaseService.instance.getAllFaces();
      final match = _faceRecognition.findMatch(result.embedding!, storedFaces);

      if (match != null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(
            '/home',
            arguments: {'userName': match},
          );
        }
      } else {
        _showError('Rosto não reconhecido');
        _resetLiveness();
      }
    } catch (e) {
      _showError('Erro na autenticação: $e');
      _resetLiveness();
    }
  }

  void _resetLiveness() {
    _livenessService.reset();
    _isAuthenticating = false;
    _cameraController?.startImageStream(_processFrame);
    if (mounted) setState(() {});
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Widget _buildRegisteredUsers() {
    final users = DatabaseService.instance.getRegisteredUsers();
    if (users.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people, color: Colors.white70, size: 16),
          const SizedBox(width: 8),
          Text(
            users.join(', '),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  void _showResetDialog() {
    final users = DatabaseService.instance.getRegisteredUsers();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resetar dados'),
        content: Text(
          'Usuários cadastrados: ${users.join(", ")}\n\n'
          'Deseja excluir todos os dados e recomeçar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              await DatabaseService.instance.deleteAll();
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                await _disposeCamera();
                _hasRegisteredFaces = false;
                _livenessService.reset();
                setState(() {});
              }
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Resetar'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _disposeCamera();
    _faceDetector.dispose();
    _faceRecognition.dispose();
    super.dispose();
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
  Widget build(BuildContext context) {
    if (!_hasRegisteredFaces) {
      return _buildNoRegistration();
    }

    return Scaffold(
      body: _cameraController == null || !_cameraController!.value.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                _buildCameraPreview(),
                if (_faces.isNotEmpty)
                  FaceOverlay(
                    faces: _faces,
                    imageSize: Size(
                      _cameraController!.value.previewSize!.height,
                      _cameraController!.value.previewSize!.width,
                    ),
                    cameraLensDirection:
                        _cameraController!.description.lensDirection,
                    isValid: _livenessService.isComplete,
                  ),
                _buildOverlay(),
              ],
            ),
    );
  }

  Widget _buildNoRegistration() {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.face,
                      size: 80,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Facial Recognition',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Autenticação facial offline com detecção de liveness',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 64),
                  FilledButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).pushNamed('/register');
                      if (mounted) {
                        _hasRegisteredFaces =
                            DatabaseService.instance.hasRegisteredFaces();
                        if (_hasRegisteredFaces) {
                          // Reinicializa a câmera completamente
                          await _disposeCamera();
                          _livenessService.reset();
                          await _initCamera();
                        }
                        setState(() {});
                      }
                    },
                    icon: const Icon(Icons.person_add),
                    label: const Text('Registrar Rosto'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(200, 50),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraPreview() {
    return CameraView(controller: _cameraController!);
  }

  Widget _buildOverlay() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(32),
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
            _buildLivenessIndicator(),
            const SizedBox(height: 24),
            Text(
              _isAuthenticating
                  ? 'Autenticando...'
                  : _faces.isEmpty
                      ? 'Posicione seu rosto no centro'
                      : _livenessService.instruction,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            _buildRegisteredUsers(),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () async {
                    await _cameraController?.stopImageStream();
                    await Navigator.of(context).pushNamed('/register');
                    if (mounted) {
                      _hasRegisteredFaces =
                          DatabaseService.instance.hasRegisteredFaces();
                      _livenessService.reset();
                      _faces = [];
                      _isAuthenticating = false;
                      if (_cameraController != null && _cameraController!.value.isInitialized) {
                        _cameraController!.startImageStream(_processFrame);
                      }
                      setState(() {});
                    }
                  },
                  icon: const Icon(Icons.person_add, color: Colors.white70),
                  label: const Text(
                    'Adicionar pessoa',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
                const SizedBox(width: 16),
                TextButton.icon(
                  onPressed: () => _showResetDialog(),
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  label: const Text(
                    'Limpar todos',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLivenessIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildStep(
          icon: Icons.visibility,
          label: 'Piscar',
          completed: _livenessService.currentStep != LivenessStep.blink,
          active: _livenessService.currentStep == LivenessStep.blink,
        ),
        Container(
          width: 40,
          height: 2,
          color: _livenessService.currentStep != LivenessStep.blink
              ? Colors.green
              : Colors.white30,
        ),
        _buildStep(
          icon: Icons.rotate_left,
          label: 'Virar',
          completed: _livenessService.isComplete,
          active: _livenessService.currentStep == LivenessStep.turnHead,
        ),
      ],
    );
  }

  Widget _buildStep({
    required IconData icon,
    required String label,
    required bool completed,
    required bool active,
  }) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: completed
                ? Colors.green
                : active
                    ? Colors.amber
                    : Colors.white24,
          ),
          child: Icon(
            completed ? Icons.check : icon,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: completed
                ? Colors.green
                : active
                    ? Colors.amber
                    : Colors.white54,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
