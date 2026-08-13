import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class RapidCaptureScreen extends StatefulWidget {
  const RapidCaptureScreen({super.key});

  @override
  State<RapidCaptureScreen> createState() => _RapidCaptureScreenState();
}

class _RapidCaptureScreenState extends State<RapidCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  final List<XFile> _captures = [];
  bool _initializing = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      controller.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  Future<void> _initializeCamera() async {
    if (mounted) {
      setState(() {
        _initializing = true;
        _error = null;
      });
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('no_camera');
      final rear = cameras.where(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      final camera = rear.isNotEmpty ? rear.first : cameras.first;
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = switch (error.code) {
          'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' =>
            'Camera access is off. Allow it in Settings, or choose photos instead.',
          _ => 'The camera is unavailable right now.',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'No camera is available on this device.';
      });
    }
  }

  Future<void> _takePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _capturing ||
        _captures.length >= 15) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final capture = await controller.takePicture();
      if (mounted) setState(() => _captures.add(capture));
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _retakeLast() async {
    if (_captures.isEmpty) return;
    final removed = _captures.removeLast();
    setState(() {});
    final file = File(removed.path);
    if (await file.exists()) await file.delete();
  }

  Future<void> _close() async {
    if (_captures.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final discard =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard these photos?'),
            content: Text(
              '${_captures.length} ${_captures.length == 1 ? 'photo has' : 'photos have'} not been added yet.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep taking photos'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        ) ??
        false;
    if (!discard || !mounted) return;
    for (final capture in _captures) {
      final file = File(capture.path);
      if (await file.exists()) await file.delete();
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _captures.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _CaptureHeader(count: _captures.length, onClose: _close),
              Expanded(child: _buildPreview()),
              if (_captures.isNotEmpty)
                SizedBox(
                  height: 78,
                  child: ListView.separated(
                    reverse: true,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    itemCount: _captures.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) {
                      final capture = _captures[_captures.length - 1 - index];
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(capture.path),
                          width: 52,
                          fit: BoxFit.cover,
                        ),
                      );
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
                child: Row(
                  children: [
                    SizedBox(
                      width: 84,
                      child: TextButton(
                        onPressed: _captures.isEmpty ? null : _retakeLast,
                        child: const Text('Retake'),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Semantics(
                          button: true,
                          label: 'Take garment photo',
                          child: GestureDetector(
                            onTap: _takePhoto,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4,
                                ),
                              ),
                              padding: const EdgeInsets.all(6),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _capturing
                                      ? AppColors.coral
                                      : Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 84,
                      child: TextButton(
                        onPressed: _captures.isEmpty
                            ? null
                            : () => Navigator.pop(context, _captures),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreview() {
    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white,
                size: 52,
              ),
              const SizedBox(height: 18),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppTypography.bodyLarge.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: _initializeCamera,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(controller),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 230,
                height: 320,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .68),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 18,
            child: Text(
              _captures.length >= 15
                  ? '15-piece batch ready'
                  : 'One garment at a time · plain background works best',
              textAlign: TextAlign.center,
              style: AppTypography.labelMedium.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _CaptureHeader extends StatelessWidget {
  final int count;
  final VoidCallback onClose;

  const _CaptureHeader({required this.count, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close camera',
            onPressed: onClose,
            icon: const Icon(Icons.close, color: Colors.white),
          ),
          Expanded(
            child: Text(
              'ADD YOUR PIECES',
              textAlign: TextAlign.center,
              style: AppTypography.labelMedium.copyWith(
                color: Colors.white,
                letterSpacing: 1.4,
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Center(
              child: Text(
                '$count/15',
                style: AppTypography.labelLarge.copyWith(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
