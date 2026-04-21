import 'package:flutter/material.dart';
import 'screens/customer_screen.dart';
import 'screens/message_screen.dart';
import 'screens/security_scan_screen.dart';
import 'screens/model_settings_screen.dart';
import 'screens/link_scanner_screen.dart';
import 'services/message_service.dart';
import 'painters/donut_chart_painter.dart';


void main() {
  runApp(const FastHuntApp());
}


class FastHuntApp extends StatelessWidget {
  const FastHuntApp({super.key});


  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SEA Crack Security',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6366F1)),
        useMaterial3: true,
        fontFamily: 'Inter',
      ),
      debugShowCheckedModeBanner: false,
      home: const FastHuntMainScreen(),
    );
  }
}


class FastHuntMainScreen extends StatefulWidget {
  const FastHuntMainScreen({super.key});

  @override
  State<FastHuntMainScreen> createState() => _FastHuntMainScreenState();
}


class _FastHuntMainScreenState extends State<FastHuntMainScreen> {
  int _selectedIndex = 0;
  final MessageService _messageService = MessageService();


  @override
  void initState() {
    super.initState();
    _messageService.addListener(_updateBadge);
  }

  @override
  void dispose() {
    _messageService.removeListener(_updateBadge);
    super.dispose();
  }

  void _updateBadge() {
    if (mounted) {
      setState(() {});
    }
  }


  @override
  Widget build(BuildContext context) {
    final screens = [
      const SecurityScanScreen(),
      const LinkScannerScreen(),
      const CustomerScreen(),
      const MessageScreen(),
      const ModelSettingsScreen(),
    ];


    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Row(
        children: [
          Container(
            width: 280,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1E1E2E),
                  Color(0xFF1A1A28),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(2, 0),
                ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF6366F1).withOpacity(0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.rocket_launch_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'SEA Crack',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildNavItem(Icons.security_rounded, 'Security Scan', 0),
                        _buildNavItem(Icons.link_rounded, 'Link Scanner', 1),
                        _buildNavItem(Icons.people_rounded, 'Customers', 2),
                        _buildNavItem(
                          Icons.notifications_rounded, 
                          'Messages', 
                          3, 
                          badge: _messageService.unreadCount > 0 
                              ? '${_messageService.unreadCount}' 
                              : null
                        ),
                        
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          child: Divider(
                            color: Colors.white.withOpacity(0.1),
                            thickness: 1,
                          ),
                        ),
                        
                        _buildNavItem(Icons.tune_rounded, 'ML Settings', 4),
                      ],
                    ),
                  ),
                ),
                
                // Container(
                //   margin: const EdgeInsets.all(24),
                //   padding: const EdgeInsets.all(20),
                //   decoration: BoxDecoration(
                //     gradient: LinearGradient(
                //       colors: [
                //         const Color(0xFF6366F1).withOpacity(0.2),
                //         const Color(0xFF8B5CF6).withOpacity(0.1),
                //       ],
                //     ),
                //     borderRadius: BorderRadius.circular(16),
                //     border: Border.all(
                //       color: const Color(0xFF6366F1).withOpacity(0.3),
                //       width: 1,
                //     ),
                //   ),
                //   child: Column(
                //     children: [
                //       SizedBox(
                //         width: 80,
                //         height: 80,
                //         child: CustomPaint(
                //           painter: DonutChartPainter(75.0),
                //         ),
                //       ),
                //       const SizedBox(height: 12),
                //       const Text(
                //         'System Health',
                //         style: TextStyle(
                //           color: Colors.white70,
                //           fontSize: 12,
                //         ),
                //       ),
                //       const SizedBox(height: 4),
                //       const Text(
                //         '75%',
                //         style: TextStyle(
                //           color: Colors.white,
                //           fontSize: 20,
                //           fontWeight: FontWeight.bold,
                //         ),
                //       ),
                //     ],
                //   ),
                // ),
              ],
            ),
          ),
          
          Expanded(
            child: _selectedIndex < screens.length 
                ? screens[_selectedIndex] 
                : const Center(child: Text('Coming Soon')),
          ),
        ],
      ),
    );
  }


  Widget _buildNavItem(IconData icon, String title, int index, {String? badge}) {
    final isActive = _selectedIndex == index;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedIndex = index),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: isActive
                  ? LinearGradient(
                      colors: [
                        const Color(0xFF6366F1).withOpacity(0.15),
                        const Color(0xFF8B5CF6).withOpacity(0.1),
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(12),
              border: isActive
                  ? Border.all(
                      color: const Color(0xFF6366F1).withOpacity(0.3),
                      width: 1,
                    )
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isActive ? const Color(0xFF6366F1) : Colors.white54,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    color: isActive ? Colors.white : Colors.white70,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                    fontSize: 14,
                  ),
                ),
                if (badge != null) ...[
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
