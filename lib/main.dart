import 'package:flutter/material.dart';
import 'services/appwrite_service.dart';
import 'screens/student_dashboard.dart';
import 'screens/guard_dashboard.dart';
import 'screens/authority_dashboard.dart';

// Global appwrite service initialization
final appwriteService = AppwriteService();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const IntelliLogApp());
}

class IntelliLogApp extends StatelessWidget {
  const IntelliLogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IntelliLog',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF090D16),
        fontFamily: 'Roboto',
      ),
      home: const RoleSelectionScreen(),
    );
  }
}

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> with SingleTickerProviderStateMixin {
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Cyberpunk grid/radial ambient background
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -0.3),
                radius: 1.2,
                colors: [
                  Color(0xFF1E293B),
                  Color(0xFF0B0F19),
                  Color(0xFF070A10),
                ],
                stops: [0.0, 0.7, 1.0],
              ),
            ),
          ),
          
          // Overlay scanning lines or grid effect for tech vibe
          Positioned.fill(
            child: Opacity(
              opacity: 0.03,
              child: GridPaper(
                color: Colors.blueAccent,
                divisions: 1,
                subdivisions: 1,
                interval: 30,
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Brand Identity Header
                    AnimatedBuilder(
                      animation: _glowController,
                      builder: (context, child) {
                        return Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0B0F19).withValues(alpha: 0.6),
                            border: Border.all(
                              color: Colors.blueAccent.withValues(alpha: 0.3 + (_glowController.value * 0.4)),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.blueAccent.withValues(alpha: 0.1 + (_glowController.value * 0.2)),
                                blurRadius: 20 + (_glowController.value * 10),
                                spreadRadius: 2,
                              )
                            ],
                          ),
                          child: const Icon(
                            Icons.shield_outlined,
                            size: 64,
                            color: Colors.blueAccent,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'INTELLILOG ACCESS',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 2.0,
                        shadows: [
                          Shadow(
                            color: Colors.blueAccent,
                            offset: Offset(0, 0),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'AI-Powered Hall Biometric Terminal',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.blueGrey.shade300,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 50),

                    // Modern futuristic role cards
                    _buildInteractiveRoleCard(
                      context: context,
                      title: 'Student Identity Card',
                      subtitle: 'Access digital ID & live gate pass status',
                      icon: Icons.badge_outlined,
                      glowColor: const Color(0xFF3B82F6),
                      destination: const StudentDashboard(),
                    ),
                    const SizedBox(height: 20),
                    _buildInteractiveRoleCard(
                      context: context,
                      title: 'Gate Security Terminal',
                      subtitle: 'Process real-time AI face scans',
                      icon: Icons.document_scanner_outlined,
                      glowColor: const Color(0xFFEF4444),
                      destination: const GuardDashboard(),
                    ),
                    const SizedBox(height: 20),
                    _buildInteractiveRoleCard(
                      context: context,
                      title: 'Hall Authority Panel',
                      subtitle: 'Manage residents & monitor system metrics',
                      icon: Icons.admin_panel_settings_outlined,
                      glowColor: const Color(0xFF10B981),
                      destination: const AuthorityDashboard(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveRoleCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color glowColor,
    required Widget destination,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: const Color(0xFF131A2C).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => destination),
            );
          },
          borderRadius: BorderRadius.circular(20),
          splashColor: glowColor.withValues(alpha: 0.15),
          highlightColor: glowColor.withValues(alpha: 0.05),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: glowColor.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                // Icon wrapper with custom glowing bg
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: glowColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: glowColor.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: glowColor,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.grey.shade500,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}