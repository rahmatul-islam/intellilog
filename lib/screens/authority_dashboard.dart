import 'dart:async';
import 'package:flutter/material.dart';
import '../main.dart';
import 'add_student_screen.dart';

class AuthorityDashboard extends StatefulWidget {
  const AuthorityDashboard({super.key});

  @override
  State<AuthorityDashboard> createState() => _AuthorityDashboardState();
}

class _AuthorityDashboardState extends State<AuthorityDashboard> {
  int totalInside = 0;
  int totalOutside = 0;
  StreamSubscription? _realtimeSubscription;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCurrentMetrics();
    _listenToLiveAttendance();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    super.dispose();
  }

  Future<void> _fetchCurrentMetrics() async {
    try {
      final students = await appwriteService.getAllStudentsForScanning();
      if (mounted) {
        setState(() {
          totalInside = students.where((s) => s.status == 'inside').length;
          totalOutside = students.where((s) => s.status == 'outside').length;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching metrics: $e");
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _listenToLiveAttendance() {
    _realtimeSubscription = appwriteService.listenToUpdates(appwriteService.studentsCollection).listen((event) {
      _fetchCurrentMetrics(); // Update counters in real-time
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070A10),
      appBar: AppBar(
        title: const Text('ADMIN METRICS CONSOLE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5, fontSize: 16)),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator(color: Colors.blueAccent))
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.tealAccent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.tealAccent.withValues(alpha: 0.8), blurRadius: 8, spreadRadius: 1),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'LIVE RESIDENT TELEMETRY TRACKER',
                        style: TextStyle(
                          fontSize: 12, 
                          fontWeight: FontWeight.bold, 
                          color: Colors.white30, 
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: GridView.count(
                      crossAxisCount: 2, 
                      crossAxisSpacing: 18, 
                      mainAxisSpacing: 18,
                      childAspectRatio: 0.95,
                      children: [
                        _buildMetricCard(
                          title: 'INSIDE HALL', 
                          value: totalInside.toString(), 
                          icon: Icons.home_rounded, 
                          color: Colors.tealAccent,
                          subtitle: 'Active Residents',
                        ),
                        _buildMetricCard(
                          title: 'OUTSIDE CAMPUS', 
                          value: totalOutside.toString(), 
                          icon: Icons.directions_run_rounded, 
                          color: Colors.orangeAccent,
                          subtitle: 'Signed Out',
                        ),
                        _buildMetricCard(
                          title: 'SYSTEM CLOUD', 
                          value: 'ACTIVE', 
                          icon: Icons.cloud_done_rounded, 
                          color: Colors.blueAccent,
                          subtitle: 'Database Online',
                        ),
                        GestureDetector(
                          onTap: () async {
                            await Navigator.push(
                              context, 
                              MaterialPageRoute(builder: (_) => const AddStudentScreen()),
                            );
                            _fetchCurrentMetrics(); // Refresh on back
                          },
                          child: _buildMetricCard(
                            title: 'ADD RESIDENT', 
                            value: 'NEW', 
                            icon: Icons.person_add_alt_1_rounded, 
                            color: Colors.purpleAccent,
                            subtitle: 'Enrol Biometrics',
                            isInteractive: true,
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

  Widget _buildMetricCard({
    required String title, 
    required String value, 
    required IconData icon, 
    required Color color,
    required String subtitle,
    bool isInteractive = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF131A2C).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isInteractive 
              ? color.withValues(alpha: 0.3) 
              : Colors.white.withValues(alpha: 0.06),
          width: isInteractive ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.03),
            blurRadius: 15,
            offset: const Offset(0, 5),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              if (isInteractive)
                Icon(Icons.add_circle_outline_rounded, color: color.withValues(alpha: 0.5), size: 16),
            ],
          ),
          const Spacer(),
          Text(
            value, 
            style: const TextStyle(
              fontSize: 26, 
              fontWeight: FontWeight.bold, 
              color: Colors.white,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title, 
            style: const TextStyle(
              fontSize: 10, 
              color: Colors.white30, 
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle, 
            style: TextStyle(
              fontSize: 9, 
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }
}