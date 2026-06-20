import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'dart:io';
import '../main.dart';
import '../models/student_model.dart';
import '../services/face_detector_helper.dart';

class GuardDashboard extends StatefulWidget {
  const GuardDashboard({super.key});

  @override
  State<GuardDashboard> createState() => _GuardDashboardState();
}

class _GuardDashboardState extends State<GuardDashboard>
    with SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  late FaceDetector _faceDetector;
  bool _isScanning = false;
  bool _isCameraReady = false;
  bool _isBusy = false;
  String _statusText = "Terminal Ready. Press Launch.";
  DateTime? _lastProcessedTime;

  // Face Matching Scan Results
  StudentModel? _matchedStudent;
  double _matchSimilarity = 0.0;
  bool _showMatchOverlay = false;
  bool _accessGranted = false;
  bool _isMatching = false;

  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast, // ফাস্ট ও রিয়েল-টাইম ডিটেকশন
        enableLandmarks: true,
        enableClassification: false,
      ),
    );
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _stopCamera();
    _faceDetector.close();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _stopCamera() async {
    if (_cameraController != null) {
      await _cameraController!.stopImageStream();
      await _cameraController!.dispose();
      _cameraController = null;
    }
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    final frontCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _cameraController = CameraController(
      frontCamera,
      ResolutionPreset
          .medium, // Medium offers a good balance of accuracy and latency
      enableAudio: false,
      // camera ^0.11.0-এ Android-এর CameraX ইমপ্লিমেন্টেশনে
      // ImageFormatGroup.nv21 সরাসরি রিকোয়েস্ট করায় পরিচিত বাগ আছে
      // (এটা ঠিকমতো অ্যাপ্লাই হয় না), তাই Android-এও yuv420 রাখা হলো
      // এবং নিচে ম্যানুয়ালি NV21-এ কনভার্ট করা হচ্ছে।
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.yuv420
          : ImageFormatGroup.bgra8888,
    );

    try {
      await _cameraController!.initialize();
      if (!mounted) return;

      setState(() {
        _isCameraReady = true;
        _isScanning = true;
        _statusText = "Align Face within Biometric Box...";
      });

      _cameraController!.startImageStream((CameraImage image) async {
        if (!_isScanning || _isBusy || _showMatchOverlay) return;

        final now = DateTime.now();
        // Throttle processing: run every 400ms to preserve battery/CPU
        if (_lastProcessedTime != null &&
            now.difference(_lastProcessedTime!).inMilliseconds < 400) {
          return;
        }

        _isBusy = true;
        _lastProcessedTime = now;

        try {
          final inputImage = _convertCameraImageToInputImage(
            image,
            frontCamera,
          );
          if (inputImage != null) {
            final List<Face> faces = await _faceDetector.processImage(
              inputImage,
            );

            if (faces.isNotEmpty && _isScanning && !_showMatchOverlay) {
              HapticFeedback.vibrate(); // Trigger a strong, distinct device vibration
              _isScanning = false;
              _isMatching = true;
              if (mounted) setState(() {});
              _processFaceMatching(faces.first);
            }
          }
        } catch (e) {
          debugPrint("AI Processing Error: $e");
        } finally {
          _isBusy = false;
        }
      });
    } catch (e) {
      debugPrint("Camera Error: $e");
    }
  }

  InputImage? _convertCameraImageToInputImage(
    CameraImage image,
    CameraDescription camera,
  ) {
    try {
      final imageRotation =
          InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
          InputImageRotation.rotation0deg;

      if (Platform.isAndroid) {
        // Android: ক্যামেরা yuv420 দেয়, সেটাকে ম্যানুয়ালি NV21-এ
        // কনভার্ট করা হচ্ছে, কারণ ML Kit NV21 ফরম্যাট সবচেয়ে
        // নির্ভরযোগ্যভাবে সাপোর্ট করে।
        final nv21Bytes = _convertYUV420toNV21(image);
        return InputImage.fromBytes(
          bytes: nv21Bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: imageRotation,
            format: InputImageFormat.nv21,
            bytesPerRow: image.width, // NV21-এ bytesPerRow = width
          ),
        );
      } else {
        // iOS: bgra8888 সরাসরি প্ল্যানার বাইট জোড়া দিলেই কাজ করে
        final WriteBuffer allBytes = WriteBuffer();
        for (final Plane plane in image.planes) {
          allBytes.putUint8List(plane.bytes);
        }
        final bytes = allBytes.done().buffer.asUint8List();

        return InputImage.fromBytes(
          bytes: bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: imageRotation,
            format: InputImageFormat.bgra8888,
            bytesPerRow: image.planes.first.bytesPerRow,
          ),
        );
      }
    } catch (e) {
      debugPrint("Conversion error: $e");
      return null;
    }
  }

  // YUV_420_888 (Y, U, V আলাদা প্লেন, প্রতিটির আলাদা stride হতে পারে)
  // থেকে NV21 (একটানা Y প্লেন + ইন্টারলিভড VU প্লেন) এ কনভার্ট করে।
  // এটা প্রতিটি Android ডিভাইসের ভিন্ন ভিন্ন bytesPerRow/pixelStride
  // ঠিকমতো সামলায়, যা সরাসরি বাইট জোড়া লাগালে হতো না।
  Uint8List _convertYUV420toNV21(CameraImage image) {
    final int width = image.width;
    final int height = image.height;

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final int ySize = width * height;
    final int uvSize = width * height ~/ 2;

    final Uint8List nv21 = Uint8List(ySize + uvSize);

    // --- Y প্লেন কপি (row stride padding বাদ দিয়ে) ---
    int pos = 0;
    for (int row = 0; row < height; row++) {
      final int rowStart = row * yPlane.bytesPerRow;
      nv21.setRange(pos, pos + width, yPlane.bytes, rowStart);
      pos += width;
    }

    // --- VU ইন্টারলিভড কপি (NV21-এ V আগে, তারপর U) ---
    final int uvRowStride = uPlane.bytesPerRow;
    final int uvPixelStride = uPlane.bytesPerPixel ?? 1;

    for (int row = 0; row < height ~/ 2; row++) {
      for (int col = 0; col < width ~/ 2; col++) {
        final int uvIndex = row * uvRowStride + col * uvPixelStride;

        nv21[pos++] = vPlane.bytes[uvIndex]; // V
        nv21[pos++] = uPlane.bytes[uvIndex]; // U
      }
    }

    return nv21;
  }

  Future<void> _processFaceMatching(Face face) async {
    setState(() {
      _statusText = "BIOMETRIC SCANNING: ANALYZING...";
    });

    try {
      final currentEmbedding = FaceDetectorHelper.extractEmbedding(face);
      List<StudentModel> dbStudents = await appwriteService
          .getAllStudentsForScanning();

      if (dbStudents.isEmpty) {
        setState(() {
          _isMatching = false;
          _statusText = "DB Empty. No registered residents.";
          _accessGranted = false;
          _matchedStudent = null;
          _matchSimilarity = 0.0;
          _showMatchOverlay = true;
        });
        return;
      }

      StudentModel? bestMatch;
      double minDistance = 999.0;

      // Find the closest face signature in database
      for (var student in dbStudents) {
        if (student.faceEmbedding.isEmpty) continue;
        double dist = FaceDetectorHelper.calculateDistance(
          currentEmbedding,
          student.faceEmbedding,
        );
        if (dist < minDistance) {
          minDistance = dist;
          bestMatch = student;
        }
      }

      double similarity = FaceDetectorHelper.calculateSimilarity(minDistance);

      // Verify against threshold (distance must be <= 0.15 for matching)
      if (minDistance <= 0.15 && bestMatch != null) {
        String nextPass = bestMatch.status == 'inside' ? 'EXIT' : 'ENTRY';
        bool success = await appwriteService.registerGatePass(
          bestMatch,
          nextPass,
        );

        if (success) {
          setState(() {
            _isMatching = false;
            _accessGranted = true;
            _matchedStudent = bestMatch;
            _matchSimilarity = similarity;
            _statusText = "ACCESS GRANTED: ${bestMatch!.name}";
            _showMatchOverlay = true;
          });
        } else {
          setState(() {
            _isMatching = false;
            _statusText = "Network sync error!";
            _isScanning = true;
          });
        }
      } else {
        // Unknown face or below similarity threshold
        setState(() {
          _isMatching = false;
          _accessGranted = false;
          _matchedStudent = null;
          _matchSimilarity = similarity;
          _statusText = "UNAUTHORIZED RESIDENT";
          _showMatchOverlay = true;
        });
      }
    } catch (e) {
      debugPrint("Matching error: $e");
      setState(() {
        _isMatching = false;
        _statusText = "Connection timed out!";
        _isScanning = true;
      });
    }
  }

  void _dismissOverlay() {
    setState(() {
      _showMatchOverlay = false;
      _isMatching = false;
      _accessGranted = false;
      _isScanning = true;
      _statusText = "Align Face within Biometric Box...";
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070A10),
      appBar: AppBar(
        title: const Text(
          'BIOMETRIC TERMINAL',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            fontSize: 16,
          ),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Cyber HUD styling & scan frame
          Column(
            children: [
              const SizedBox(height: 10),

              // Top Engine Status Metrics Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildHUDMetric('AI ENGINE', 'ACTIVE', Colors.greenAccent),
                    _buildHUDMetric('THRESHOLD', '0.15 L2', Colors.blueAccent),
                    _buildHUDMetric(
                      'RECOGNITION',
                      'BIOMETRIC',
                      Colors.tealAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),

              // Camera Preview Frame
              Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer sci-fi neon camera frame
                    Container(
                      width: 290,
                      height: 370,
                      decoration: BoxDecoration(
                        color: const Color(0xFF131A2C).withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(
                          color: _isScanning
                              ? Colors.blueAccent.withValues(alpha: 0.6)
                              : ((_isMatching || _accessGranted)
                                    ? Colors.tealAccent
                                    : Colors.redAccent),
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                (_isScanning
                                        ? Colors.blueAccent
                                        : ((_isMatching || _accessGranted)
                                              ? Colors.tealAccent
                                              : Colors.redAccent))
                                    .withValues(alpha: 0.15),
                            blurRadius: 25,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: _isCameraReady
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(37),
                              child: CameraPreview(_cameraController!),
                            )
                          : const Center(
                              child: Icon(
                                Icons.face_unlock_rounded,
                                size: 85,
                                color: Colors.white10,
                              ),
                            ),
                    ),

                    // Glassmorphic Scanner Target brackets
                    if (_isCameraReady)
                      Positioned(
                        child: Container(
                          width: 230,
                          height: 310,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                      ),

                    // Laser Scanning sweeping bar animation
                    if (_isScanning && _isCameraReady && !_showMatchOverlay)
                      AnimatedBuilder(
                        animation: _animationController,
                        builder: (context, child) {
                          return Positioned(
                            top: 40 + (_animationController.value * 290),
                            child: Container(
                              width: 220,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.blueAccent.shade400,
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.blueAccent.shade400
                                        .withValues(alpha: 0.8),
                                    blurRadius: 15,
                                    spreadRadius: 3,
                                  ),
                                  BoxShadow(
                                    color: Colors.blueAccent.withValues(
                                      alpha: 0.4,
                                    ),
                                    blurRadius: 30,
                                    spreadRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                    // Scanning state overlay text inside the camera container
                    if (_isCameraReady)
                      Positioned(
                        bottom: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _isScanning
                                  ? Colors.blueAccent.withValues(alpha: 0.4)
                                  : (_isMatching
                                        ? Colors.amberAccent.withValues(
                                            alpha: 0.4,
                                          )
                                        : (_accessGranted
                                              ? Colors.tealAccent.withValues(
                                                  alpha: 0.4,
                                                )
                                              : Colors.redAccent.withValues(
                                                  alpha: 0.4,
                                                ))),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isScanning) ...[
                                const SizedBox(
                                  width: 10,
                                  height: 10,
                                  child: CircularProgressIndicator(
                                    color: Colors.blueAccent,
                                    strokeWidth: 1.5,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  "SCANNING FOR FACE...",
                                  style: TextStyle(
                                    color: Colors.blueAccent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ] else if (_isMatching) ...[
                                const SizedBox(
                                  width: 10,
                                  height: 10,
                                  child: CircularProgressIndicator(
                                    color: Colors.amberAccent,
                                    strokeWidth: 1.5,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  "FACE DETECTED! ANALYZING...",
                                  style: TextStyle(
                                    color: Colors.amberAccent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ] else ...[
                                Icon(
                                  _accessGranted
                                      ? Icons.check_circle_outline
                                      : Icons.error_outline,
                                  color: _accessGranted
                                      ? Colors.tealAccent
                                      : Colors.redAccent,
                                  size: 14,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _accessGranted
                                      ? "MATCH COMPLETED"
                                      : "MATCH FAILED",
                                  style: TextStyle(
                                    color: _accessGranted
                                        ? Colors.tealAccent
                                        : Colors.redAccent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 35),

              // Status text indicator
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF131A2C).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _isScanning
                            ? Colors.blueAccent
                            : (_accessGranted
                                  ? Colors.tealAccent
                                  : Colors.redAccent),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (_isScanning
                                        ? Colors.blueAccent
                                        : (_accessGranted
                                              ? Colors.tealAccent
                                              : Colors.redAccent))
                                    .withValues(alpha: 0.8),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _statusText.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          letterSpacing: 1,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Courier',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),

              // Activation Button
              if (!_isCameraReady)
                Padding(
                  padding: const EdgeInsets.only(bottom: 50),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blueAccent.withValues(alpha: 0.25),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _initializeCamera,
                      icon: const Icon(
                        Icons.power_settings_new_rounded,
                        size: 24,
                      ),
                      label: const Text(
                        'LAUNCH AI TERMINAL',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 44,
                          vertical: 20,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 30),
            ],
          ),

          // Slide-up Biometric Face Match Overlay sheet
          if (_showMatchOverlay) _buildMatchOverlaySheet(),
        ],
      ),
    );
  }

  Widget _buildHUDMetric(String title, String val, Color col) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white30,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          val,
          style: TextStyle(
            color: col,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
            fontFamily: 'Courier',
          ),
        ),
      ],
    );
  }

  Widget _buildMatchOverlaySheet() {
    return Positioned.fill(
      child: Stack(
        children: [
          // Semi-transparent background blur
          GestureDetector(
            onTap: _dismissOverlay,
            child: Container(color: Colors.black.withValues(alpha: 0.75)),
          ),

          // Slider layout
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(32),
                ),
                border: Border.all(
                  color: _accessGranted
                      ? Colors.tealAccent.withValues(alpha: 0.3)
                      : Colors.redAccent.withValues(alpha: 0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                        (_accessGranted ? Colors.tealAccent : Colors.redAccent)
                            .withValues(alpha: 0.15),
                    blurRadius: 30,
                    spreadRadius: 3,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pull handler icon
                  Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Match status banner
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _accessGranted ? Icons.gpp_good : Icons.gpp_bad,
                        color: _accessGranted
                            ? Colors.tealAccent
                            : Colors.redAccent,
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _accessGranted ? 'ACCESS GRANTED' : 'ACCESS DENIED',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _accessGranted
                              ? Colors.tealAccent
                              : Colors.redAccent,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  if (_accessGranted && _matchedStudent != null) ...[
                    // Resident Info card
                    Row(
                      children: [
                        // Glow photo container
                        Container(
                          width: 85,
                          height: 85,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.tealAccent,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.tealAccent.withValues(alpha: 0.2),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.white10,
                            backgroundImage:
                                (_matchedStudent!.imageUrl != null &&
                                    _matchedStudent!.imageUrl!.isNotEmpty)
                                ? NetworkImage(_matchedStudent!.imageUrl!)
                                : null,
                            child:
                                (_matchedStudent!.imageUrl == null ||
                                    _matchedStudent!.imageUrl!.isEmpty)
                                ? const Icon(
                                    Icons.person,
                                    size: 40,
                                    color: Colors.white30,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _matchedStudent!.name,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'STUDENT ID: ${_matchedStudent!.id}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade400,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Courier',
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Badge details
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.blueAccent.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.blueAccent.withValues(
                                            alpha: 0.3,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        'PASS TYPE: ${_matchedStudent!.status == 'inside' ? 'EXIT' : 'ENTRY'}',
                                        style: const TextStyle(
                                          color: Colors.blueAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.tealAccent.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.tealAccent.withValues(
                                            alpha: 0.3,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        'MATCH: ${_matchSimilarity.toStringAsFixed(1)}%',
                                        style: const TextStyle(
                                          color: Colors.tealAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    // Unauthorized prompt details
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.redAccent.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'UNIDENTIFIED IDENTITY SIGNATURE',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              fontFamily: 'Courier',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _matchedStudent == null && _matchSimilarity == 0.0
                                ? 'No registered residents are in the database. Please register users first.'
                                : 'No matching biometric signature found (similarity is below secure limit).',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 36),

                  // Action button
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _dismissOverlay,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accessGranted
                            ? Colors.tealAccent
                            : Colors.redAccent,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        _accessGranted ? 'CONFIRM & LOCK' : 'RESET SCANNER',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 1.0,
                        ),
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
