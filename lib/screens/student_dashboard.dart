import 'dart:async';
import 'package:flutter/material.dart';
import '../main.dart';
import '../models/student_model.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> with SingleTickerProviderStateMixin {
  StudentModel? student;
  bool isLoading = true;
  StreamSubscription? _realtimeSubscription;
  final String testStudentId = '2303016'; // Ratul (Demo ID)
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _loadStudentData();
    _startRealtimeListener();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    _glowController.dispose();
    super.dispose();
  }

  Future<void> _loadStudentData() async {
    try {
      final data = await appwriteService.getStudentData(testStudentId);
      setState(() {
        student = data;
        isLoading = false;
      });
    } catch (e) {
      debugPrint("Error loading student: $e");
      setState(() => isLoading = false);
    }
  }

  void _startRealtimeListener() {
    _realtimeSubscription = appwriteService.listenToUpdates(appwriteService.studentsCollection).listen((event) {
      final payloadData = event.payload;

      if (payloadData['\$id'] == testStudentId) {
        setState(() {
          student = StudentModel.fromMap({
            '\$id': payloadData['\$id'],
            ...payloadData
          });
        });
        debugPrint("➔ Student Status Synchronized via Appwrite Realtime: ${student?.status}");
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    bool isInside = student?.status == 'inside';

    return Scaffold(
      backgroundColor: const Color(0xFF070A10),
      appBar: AppBar(
        title: const Text('RESIDENT PORTAL', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5, fontSize: 16)),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.blueAccent))
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  
                  // Holographic Biometric Resident Pass Card
                  AnimatedBuilder(
                    animation: _glowController,
                    builder: (context, child) {
                      return Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isInside
                                ? [
                                    const Color(0xFF0F766E).withValues(alpha: 0.8),
                                    const Color(0xFF115E59).withValues(alpha: 0.9),
                                    const Color(0xFF134E4A).withValues(alpha: 0.95),
                                  ]
                                : [
                                    const Color(0xFF1E3A8A).withValues(alpha: 0.8),
                                    const Color(0xFF1E40AF).withValues(alpha: 0.9),
                                    const Color(0xFF172554).withValues(alpha: 0.95),
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(
                            color: (isInside ? Colors.tealAccent : Colors.blueAccent)
                                .withValues(alpha: 0.35 + (_glowController.value * 0.2)),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (isInside ? Colors.tealAccent : Colors.blueAccent)
                                  .withValues(alpha: 0.12 + (_glowController.value * 0.1)),
                              blurRadius: 25 + (_glowController.value * 10),
                              spreadRadius: 2,
                              offset: const Offset(0, 8),
                            )
                          ],
                        ),
                        child: child,
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'HALL RESIDENTIAL ID',
                                  style: TextStyle(
                                    color: Colors.white70, 
                                    fontWeight: FontWeight.bold, 
                                    fontSize: 12, 
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'INTELLILOG SECURITY GATE',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.4), 
                                    fontSize: 9, 
                                    fontWeight: FontWeight.w600, 
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white10,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.nfc_rounded, color: Colors.white.withValues(alpha: 0.7), size: 16),
                                  const SizedBox(width: 4),
                                  Text(
                                    'ACTIVE', 
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.7), 
                                      fontSize: 9, 
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 35),

                        // Photo & Microchip Section
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Glowing Photo container
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: (isInside ? Colors.tealAccent : Colors.blueAccent).withValues(alpha: 0.6),
                                  width: 2.5,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 46,
                                backgroundColor: Colors.white12,
                                backgroundImage: (student?.imageUrl != null && student!.imageUrl!.isNotEmpty)
                                    ? NetworkImage(student!.imageUrl!)
                                    : null,
                                child: (student?.imageUrl == null || student!.imageUrl!.isEmpty)
                                    ? const Icon(Icons.face_retouching_natural_rounded, size: 48, color: Colors.white30)
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 24),
                            
                            // Futuristic Microchip Icon Representation
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Gold Microchip Graphic
                                  Container(
                                    width: 42,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFBBF24).withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFFD97706), width: 1.5),
                                    ),
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: GridPaper(
                                            color: const Color(0xFFD97706),
                                            divisions: 2,
                                            subdivisions: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'BIOMETRIC DATA CHIP',
                                    style: TextStyle(color: Colors.white30, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    '128-BIT SIGNATURE SECURE',
                                    style: TextStyle(color: Colors.white60, fontSize: 9, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 35),

                        // Resident Bio & Name Details
                        Text(
                          student?.name.toUpperCase() ?? 'NO NAME FOUND',
                          style: const TextStyle(
                            color: Colors.white, 
                            fontSize: 24, 
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'STUDENT ID: ${student?.id ?? "UNKNOWN"}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6), 
                            fontSize: 13, 
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Courier',
                          ),
                        ),
                        
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Divider(height: 1, color: Colors.white12),
                        ),

                        // Animated Status badge
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: isInside ? Colors.tealAccent : Colors.orangeAccent,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (isInside ? Colors.tealAccent : Colors.orangeAccent).withValues(alpha: 0.8),
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              isInside ? 'STATUS: INSIDE RESIDENCE' : 'STATUS: OUTSIDE RESIDENCE',
                              style: const TextStyle(
                                color: Colors.white, 
                                fontWeight: FontWeight.bold, 
                                fontSize: 13, 
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 35),
                  
                  // Bottom Help tip card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131A2C).withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, color: Colors.blueAccent, size: 24),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'REAL-TIME TRACKING ACTIVE',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'This pass status is linked automatically to the Appwrite terminal database. It will sync dynamically upon entry or exit.',
                                style: TextStyle(color: Colors.grey.shade400, fontSize: 11, height: 1.4),
                              ),
                            ],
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