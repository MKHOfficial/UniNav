import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import 'corridor_painter.dart';

class ArPreviewScreen extends StatefulWidget {
  final String destinationName;
  final String instruction;
  const ArPreviewScreen({
    super.key,
    required this.destinationName,
    required this.instruction,
  });

  @override
  State<ArPreviewScreen> createState() => _ArPreviewScreenState();
}

class _ArPreviewScreenState extends State<ArPreviewScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  bool _cameraLoading = true;
  bool _cameraStarting = false;
  bool _processingFrame = false;
  bool _lifecycleActive = true;
  String? _cameraError;
  String? _frameMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_openCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lifecycleActive = true;
      if (_cameraController == null) {
        unawaited(_openCamera());
      }
      return;
    }

    _lifecycleActive = false;
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    if (mounted) {
      setState(() {
        _cameraLoading = false;
      });
    }
  }

  Future<void> _openCamera() async {
    if (_cameraStarting || !mounted) return;
    _cameraStarting = true;
    setState(() {
      _cameraLoading = true;
      _cameraError = null;
    });

    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('No camera was found on this device.');
      }
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _cameraController = controller;
      await controller.initialize();
      if (!mounted || !identical(_cameraController, controller)) {
        return;
      }
      setState(() {
        _cameraLoading = false;
      });
    } on CameraException catch (error) {
      if (controller != null && !identical(_cameraController, controller)) {
        return;
      }
      _cameraController = null;
      await controller?.dispose();
      if (mounted) {
        setState(() {
          _cameraLoading = false;
          _cameraError = _cameraErrorMessage(error);
        });
      }
    } catch (error) {
      if (controller != null && !identical(_cameraController, controller)) {
        return;
      }
      _cameraController = null;
      await controller?.dispose();
      if (mounted) {
        setState(() {
          _cameraLoading = false;
          _cameraError = 'Could not open the camera: $error';
        });
      }
    } finally {
      _cameraStarting = false;
      if (mounted &&
          _lifecycleActive &&
          _cameraController == null &&
          _cameraError == null) {
        unawaited(_openCamera());
      }
    }
  }

  String _cameraErrorMessage(CameraException error) {
    if (error.code.toLowerCase().contains('permission') ||
        error.code.toLowerCase().contains('accessdenied')) {
      return 'Camera access is blocked. Allow camera permission in your browser or device settings, then retry.';
    }
    return 'Could not open the camera (${error.code}). ${error.description ?? ''}';
  }

  Future<void> _analyzeFrame() async {
    final controller = _cameraController;
    if (_processingFrame ||
        controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    setState(() {
      _processingFrame = true;
      _frameMessage = null;
    });
    try {
      final image = await controller.takePicture();
      final result = await Api.postImage('/api/vision/recognize', image);
      if (mounted) {
        setState(() {
          _frameMessage =
              'Frame processed: ${result['detected_features']} visual features. Landmark identification is not enabled.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _frameMessage = 'Frame processing failed: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _processingFrame = false;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    final cameraReady = controller != null && controller.value.isInitialized;
    return Scaffold(
      backgroundColor: const Color(0xFF101C2B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101C2B),
        foregroundColor: Colors.white,
        title: const Text('AR guidance'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (cameraReady)
            CameraPreview(controller)
          else
            CustomPaint(painter: CorridorPainter()),
          Positioned(
            top: 20,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .42),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: Colors.white),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.destinationName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const Text(
                          'Academic Block · Floor 2',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_cameraError != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .72),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _cameraError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _openCamera,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry camera'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  const Icon(
                    Icons.keyboard_double_arrow_up_rounded,
                    color: Color(0xFF65E5FF),
                    size: 100,
                  ),
                  Text(
                    widget.instruction,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _cameraLoading
                        ? 'Opening camera...'
                        : cameraReady
                        ? 'Live camera preview · guidance overlay'
                        : 'Camera preview is paused.',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_frameMessage != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .72),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _frameMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: cameraReady && !_processingFrame
                        ? _analyzeFrame
                        : null,
                    icon: _processingFrame
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.image_search_rounded),
                    label: Text(
                      _processingFrame
                          ? 'Processing frame...'
                          : 'Analyze frame (ORB)',
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Camera preview and route overlay; landmark positioning is not enabled.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
