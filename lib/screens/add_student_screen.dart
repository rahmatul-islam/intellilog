import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../main.dart';
import '../services/face_detector_helper.dart';

class AddStudentScreen extends StatefulWidget {
  const AddStudentScreen({super.key});

  @override
  State<AddStudentScreen> createState() => _AddStudentScreenState();
}

class _AddStudentScreenState extends State<AddStudentScreen> {
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  File? _imageFile;
  bool _isLoading = false;
  bool _faceDetected = false;
  bool _isAnalyzing = false;
  List<double> _extractedEmbedding = [];

  final ImagePicker _picker = ImagePicker();
  late final FaceDetector _faceDetector;

  @override
  void initState() {
    super.initState();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableLandmarks: true,
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
  }

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _faceDetector.close();
    super.dispose();
  }

  Future<void> _showImagePickerOptions() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Upload Resident Photo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              'Make sure the face is well-lit and clearly visible',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 24),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.blueAccent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.camera_alt, color: Colors.blueAccent),
              ),
              title: const Text('Capture with Camera', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.teal.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.photo_library, color: Colors.teal),
              ),
              title: const Text('Select from Gallery', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? image = await _picker.pickImage(source: source, imageQuality: 80);
    if (image == null) return;

    setState(() {
      _imageFile = File(image.path);
      _isAnalyzing = true;
      _faceDetected = false;
      _extractedEmbedding = [];
    });

    try {
      final inputImage = InputImage.fromFilePath(image.path);
      final List<Face> faces = await _faceDetector.processImage(inputImage);

      if (!mounted) return;

      if (faces.isEmpty) {
        _showSnackBar('No face detected! Please take a clear face photo.', Colors.orange);
        setState(() {
          _imageFile = null;
        });
      } else if (faces.length > 1) {
        _showSnackBar('Multiple faces detected! Please ensure only one person is in the photo.', Colors.amber);
        setState(() {
          _imageFile = null;
        });
      } else {
        // Success
        final face = faces.first;
        final embedding = FaceDetectorHelper.extractEmbedding(face);
        
        setState(() {
          _faceDetected = true;
          _extractedEmbedding = embedding;
        });
        _showSnackBar('Face biometric features analyzed successfully!', Colors.green);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Biometric analysis error: $e', Colors.redAccent);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  Future<void> _registerStudent() async {
    if (_idController.text.trim().isEmpty || _nameController.text.trim().isEmpty) {
      _showSnackBar('Please input student ID and name', Colors.orange);
      return;
    }

    if (_imageFile == null || !_faceDetected || _extractedEmbedding.isEmpty) {
      _showSnackBar('Please upload and verify a face picture first', Colors.orange);
      return;
    }

    setState(() => _isLoading = true);

    try {
      bool success = await appwriteService.registerNewStudent(
        studentId: _idController.text.trim(),
        name: _nameController.text.trim(),
        faceEmbedding: _extractedEmbedding,
        imagePath: _imageFile!.path,
      );

      if (success) {
        _showSuccessDialog();
      } else {
        _showSnackBar('Registration failed! Please check cloud storage permissions.', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w500)),
        backgroundColor: color.withValues(alpha: 0.9),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF0F172A),
        title: const Column(
          children: [
            Icon(Icons.verified, color: Colors.tealAccent, size: 70),
            SizedBox(height: 12),
            Text(
              'Success!',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'Resident has been registered successfully with AI biometrics cloud signature!',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // close dialog
                Navigator.pop(context); // return to dashboard
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.tealAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              ),
              child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      appBar: AppBar(
        title: const Text('Add Student Portal', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          children: [
            const SizedBox(height: 10),
            
            // Photo Selection Section with glowing scanner frame
            GestureDetector(
              onTap: _isAnalyzing ? null : _showImagePickerOptions,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      color: const Color(0xFF131A2C).withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _faceDetected 
                            ? Colors.tealAccent.withValues(alpha: 0.8) 
                            : (_imageFile != null ? Colors.amberAccent.withValues(alpha: 0.8) : Colors.blueAccent.withValues(alpha: 0.5)),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (_faceDetected ? Colors.tealAccent : Colors.blueAccent).withValues(alpha: 0.15),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: _imageFile != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(85),
                            child: Image.file(_imageFile!, fit: BoxFit.cover),
                          )
                        : const Icon(Icons.add_a_photo_outlined, size: 48, color: Colors.blueAccent),
                  ),
                  
                  // Scanning shimmer when analyzing
                  if (_isAnalyzing)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(color: Colors.blueAccent),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            // Face Biometrics analysis badge status
            if (_isAnalyzing)
              _buildStatusBadge('Analyzing Face Biometrics...', Colors.blue, Icons.sync)
            else if (_faceDetected)
              _buildStatusBadge('Face Biometrics Verified ✔', Colors.teal, Icons.verified_user)
            else if (_imageFile != null && !_faceDetected)
              _buildStatusBadge('Biometric Validation Failed', Colors.redAccent, Icons.gpp_bad)
            else
              _buildStatusBadge('Face Biometric Signature Required', Colors.grey, Icons.face_retouching_natural),

            const SizedBox(height: 40),

            // Form container
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF131A2C).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _idController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Student ID',
                      labelStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: const Icon(Icons.badge, color: Colors.blueAccent),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Colors.blueAccent, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Full Name',
                      labelStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: const Icon(Icons.person, color: Colors.blueAccent),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Colors.blueAccent, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),

            // Save to Cloud submit button
            SizedBox(
              width: double.infinity,
              height: 58,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: (_faceDetected ? Colors.tealAccent : Colors.grey).withValues(alpha: 0.15),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    )
                  ],
                ),
                child: ElevatedButton(
                  onPressed: (_isLoading || !_faceDetected) ? null : _registerStudent,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.tealAccent,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.grey.shade800,
                    disabledForegroundColor: Colors.grey.shade500,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.black)
                      : const Text(
                          'Save to Cloud Database',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String text, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
