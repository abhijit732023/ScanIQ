import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:ui';

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage>
    with TickerProviderStateMixin {
  final MobileScannerController controller = MobileScannerController();
  bool _isProcessing = false;
  bool _isFlashOn = false;

  // Animations
  late AnimationController _laserController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Result UI State
  bool _showResult = false;
  String _statusTitle = "";
  String _attendeeName = "";
  IconData _statusIcon = Icons.check;
  Color _statusColor = Colors.greenAccent;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    controller.start();
  }

  @override
  void dispose() {
    _laserController.dispose();
    _pulseController.dispose();
    controller.dispose();
    super.dispose();
  }

  Future<void> handleBarcode(BarcodeCapture capture) async {
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty || _isProcessing) return;

    final String? qrString = barcodes.first.rawValue;
    if (qrString == null) return;

    _isProcessing = true;
    HapticFeedback.vibrate(); // Professional haptic click

    try {
      final Map<String, dynamic> data = jsonDecode(qrString);

      final response = await http.post(
        Uri.parse(
          'https://balajidryfruits.com/scanner_admin/create_QR.php?action=update_status',
        ),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'update_status',
          'ticket_number': data['ticket_number'],
          'name': data['name'],
          'mobile_number': data['mobile_number'],
          'ticket_id': data['ticket_id'],
        }),
      );

      final result = jsonDecode(response.body);

      if (result['success'] == true) {
        _displayResult(
          "VALID TICKET",
          data['name'],
          Icons.verified,
          Colors.greenAccent,
        );
      } else {
        _displayResult(
          "ALREADY USED",
          data['name'],
          Icons.warning_amber_rounded,
          Colors.orangeAccent,
        );
      }
    } catch (e) {
      _displayResult(
        "INVALID QR",
        "UNRECOGNIZED DATA",
        Icons.error_outline,
        Colors.redAccent,
      );
    }
  }

  void _displayResult(String title, String name, IconData icon, Color color) {
    setState(() {
      _statusTitle = title;
      _attendeeName = name;
      _statusIcon = icon;
      _statusColor = color;
      _showResult = true;
    });

    // Auto-hide result and resume scanning after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _showResult = false;
          _isProcessing = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Scanner Layer
          MobileScanner(controller: controller, onDetect: handleBarcode),

          // 2. High-End Punch-Out Mask
          Stack(
            children: [
              BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: _showResult ? 10 : 0,
                  sigmaY: _showResult ? 10 : 0,
                ),
                child: Container(color: Colors.transparent),
              ),
              const ScannerMask(),
            ],
          ),

          // 3. Floating Glass Top Bar
          Positioned(
            top: 50,
            left: 25,
            right: 25,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  height: 65,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  color: Colors.white.withOpacity(0.08),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.indigoAccent.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.security,
                          color: Colors.indigoAccent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 15),
                      const Expanded(
                        child: Text(
                          "BALAJI GATEKEEPER",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          await controller.toggleTorch();
                          setState(() => _isFlashOn = !_isFlashOn);
                        },
                        icon: Icon(
                          _isFlashOn
                              ? Icons.flashlight_on
                              : Icons.flashlight_off,
                          color: _isFlashOn ? Colors.amber : Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 4. Viewfinder with Pulsing Brackets
          if (!_showResult)
            Align(
              alignment: Alignment.center,
              child: ScaleTransition(
                scale: _pulseAnimation,
                child: CustomPaint(
                  size: const Size(250, 250),
                  painter: ViewfinderPainter(
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
              ),
            ),

          // 5. Active Laser Glow
          if (!_showResult)
            Align(
              alignment: Alignment.center,
              child: AnimatedBuilder(
                animation: _laserController,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, -125 + (250 * _laserController.value)),
                    child: Container(
                      width: 220,
                      height: 3,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Colors.indigoAccent.withOpacity(0.8),
                            blurRadius: 12,
                            spreadRadius: 4,
                          ),
                        ],
                        gradient: const LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.indigoAccent,
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // 6. Modern Result Sheet (Slides in from bottom)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            bottom: _showResult ? 50 : -300,
            left: 20,
            right: 20,
            child: ResultCard(
              title: _statusTitle,
              name: _attendeeName,
              icon: _statusIcon,
              color: _statusColor,
            ),
          ),
        ],
      ),
    );
  }
}

class ResultCard extends StatelessWidget {
  final String title, name;
  final IconData icon;
  final Color color;

  const ResultCard({
    super.key,
    required this.title,
    required this.name,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(35),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            border: Border.all(
              color: Colors.white.withOpacity(0.1),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 70,
                width: 70,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 40),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                "ACCESS POINT: MAIN GATE",
                style: TextStyle(
                  color: Colors.white.withOpacity(0.4),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScannerMask extends StatelessWidget {
  const ScannerMask({super.key});

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        Colors.black.withOpacity(0.7),
        BlendMode.srcOut,
      ),
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: Colors.black,
              backgroundBlendMode: BlendMode.dstOut,
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: Container(
              height: 250,
              width: 250,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(40),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ViewfinderPainter extends CustomPainter {
  final Color color;
  ViewfinderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    double corner = 35;
    double rad = 25;

    final path = Path();
    // Top Left
    path.moveTo(0, corner);
    path.lineTo(0, rad);
    path.arcToPoint(Offset(rad, 0), radius: Radius.circular(rad));
    path.lineTo(corner, 0);

    // Top Right
    path.moveTo(size.width - corner, 0);
    path.lineTo(size.width - rad, 0);
    path.arcToPoint(Offset(size.width, rad), radius: Radius.circular(rad));
    path.lineTo(size.width, corner);

    // Bottom Left
    path.moveTo(0, size.height - corner);
    path.lineTo(0, size.height - rad);
    path.arcToPoint(
      Offset(rad, size.height),
      radius: Radius.circular(rad),
      clockwise: false,
    );
    path.lineTo(corner, size.height);

    // Bottom Right
    path.moveTo(size.width - corner, size.height);
    path.lineTo(size.width - rad, size.height);
    path.arcToPoint(
      Offset(size.width, size.height - rad),
      radius: Radius.circular(rad),
      clockwise: false,
    );
    path.lineTo(size.width, size.height - corner);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}
