import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../core/parser.dart';
import '../l10n/strings.dart';
import '../ocr/ocr_service.dart';
import 'app.dart';
import 'manual_entry_screen.dart';
import 'review_screen.dart';
import 'services.dart';

enum _Problem { denied, failed }

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.services});

  final Services services;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  _Problem? _problem;
  bool _opening = false;
  bool _reading = false;
  bool _light = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The camera belongs to other apps while this one is in the background.
    if (state == AppLifecycleState.paused) {
      _close();
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _open();
    }
  }

  void _close() {
    final camera = _camera;
    if (camera == null) return;
    setState(() {
      _camera = null;
      _light = false;
    });
    camera.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    if (_problem != null) setState(() => _problem = null);
    CameraController? camera;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('none', 'No camera was found on this device.');
      }
      camera = CameraController(
        cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        ),
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      setState(() => _camera = camera);
    } on CameraException catch (e) {
      await camera?.dispose();
      if (!mounted) return;
      setState(
        () => _problem = e.code.startsWith('CameraAccess')
            ? _Problem.denied
            : _Problem.failed,
      );
    } finally {
      _opening = false;
    }
  }

  Future<void> _toggleLight() async {
    final camera = _camera;
    if (camera == null) return;
    try {
      await camera.setFlashMode(_light ? FlashMode.off : FlashMode.torch);
      if (mounted) setState(() => _light = !_light);
    } on CameraException {
      _say((s) => s.noLight);
    }
  }

  void _say(String Function(Strings) message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message(Strings.of(context)))));
  }

  Future<void> _capture() async {
    final camera = _camera;
    if (camera == null || _reading) return;
    setState(() => _reading = true);
    try {
      if (!_light) await camera.setFlashMode(FlashMode.off);
      final photo = await camera.takePicture();
      final text = await widget.services.ocr.readAndDelete(photo.path);
      if (!mounted) return;
      final label = IngredientParser(widget.services.catalog).parse(text);
      if (label.ingredients.isEmpty) {
        _say((s) => s.noText);
        return;
      }
      // Replacing this screen also turns the camera off.
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ReviewScreen(
            services: widget.services,
            label: label,
            sourceText: text,
            scanned: true,
          ),
        ),
      );
    } on CameraException {
      _say((s) => s.photoFailed);
    } on OcrException {
      _say((s) => s.photoFailed);
    } on FileSystemException {
      _say((s) => s.photoFailed);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  void _enterManually() => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => ManualEntryScreen(services: widget.services),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final camera = _camera;
    final problem = _problem;
    if (problem != null) {
      return Scaffold(
        appBar: AppBar(),
        body: MessageView(
          icon: Icons.no_photography_outlined,
          title: strings.cameraProblemTitle,
          message: problem == _Problem.denied
              ? strings.cameraDenied
              : strings.cameraFailed,
          action: strings.enterManually,
          onAction: _enterManually,
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(strings.scan),
        actions: [
          IconButton(
            tooltip: _light ? strings.lightOff : strings.lightOn,
            onPressed: camera == null ? null : _toggleLight,
            icon: Icon(_light ? Icons.flash_on : Icons.flash_off),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: camera == null
                    ? const CircularProgressIndicator(color: Colors.white)
                    : CameraPreview(camera),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    _reading ? strings.reading : strings.cameraHelp,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: 76,
                    height: 76,
                    child: _reading
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : IconButton.filled(
                            tooltip: strings.takePhoto,
                            iconSize: 34,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              disabledBackgroundColor: Colors.white24,
                            ),
                            onPressed: camera == null ? null : _capture,
                            icon: const Icon(Icons.photo_camera),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
