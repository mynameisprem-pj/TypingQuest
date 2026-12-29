import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import 'host_screen.dart';
import 'join_screen.dart';

class LanMenuScreen extends StatelessWidget {
  const LanMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageBar('LAN race'),
      body: Stack(
        children: [
          // Static background — shouldRepaint returns false, painted once
          SizedBox.expand(child: CustomPaint(painter: _LanBgPainter())),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 40,
                    ),
                    child: Center(
                      child: kIsWeb
                          ? _buildWebWarning(context)
                          : _buildDesktopMenu(context),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopMenu(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.gold.withValues(alpha: 0.1),
            border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4), width: 1.5),
          ),
          child: const Icon(Icons.lan, color: AppTheme.gold, size: 40),
        ),
        const SizedBox(height: 20),
        Text('Race on your local network', textAlign: TextAlign.center, style: AppTheme.heading(24)),
        const SizedBox(height: 12),
        Text(
          'Play against others on the same Wi-Fi or wired network. No internet connection is needed.',
          style: AppTheme.body(15, color: AppTheme.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),

        Container(
          constraints: const BoxConstraints(maxWidth: 600),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HOW IT WORKS',
                style: AppTheme.body(12, color: AppTheme.textSecondary)
                    .copyWith(letterSpacing: 2),
              ),
              const SizedBox(height: 14),
              const _HowToStep(number: '1', text: 'One student hosts a race and shares their IP address with classmates'),
              const _HowToStep(number: '2', text: 'Other students join and enter the host\'s IP address'),
              const _HowToStep(number: '3', text: 'When everyone is ready, the host starts the race'),
              const _HowToStep(number: '4', text: 'Everyone types the same text, with everyone\'s progress shown live'),
            ],
          ),
        ),
        const SizedBox(height: 32),

        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          runSpacing: 14,
          children: [
            _LanActionButton(
              icon: Icons.dns_outlined,
              label: 'Host a race',
              subtitle: 'Create a room for your class',
              color: AppTheme.gold,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HostScreen()),
              ),
            ),
            _LanActionButton(
              icon: Icons.wifi_outlined,
              label: 'Join a race',
              subtitle: 'Enter the host\'s IP address',
              color: AppTheme.primary,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const JoinScreen()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWebWarning(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.info_outline, color: AppTheme.gold, size: 60),
        const SizedBox(height: 20),
        Text('LAN race needs the installed app',
            textAlign: TextAlign.center,
            style: AppTheme.heading(20)),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.gold.withValues(alpha: 0.3)),
          ),
          child: Text(
            'Racing over a local network needs a direct connection between devices, which web browsers do not allow. Install the Windows or Android version of TypingQuest to race.',
            style: AppTheme.body(15, color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _HowToStep extends StatelessWidget {
  final String number;
  final String text;
  const _HowToStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppTheme.gold.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
            ),
            child: Center(
              child: Text(number, style: AppTheme.body(12, color: AppTheme.gold)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: AppTheme.body(14, color: AppTheme.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class _LanActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _LanActionButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  State<_LanActionButton> createState() => _LanActionButtonState();
}

class _LanActionButtonState extends State<_LanActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 220,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _hovered ? widget.color.withValues(alpha: 0.1) : AppTheme.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _hovered ? widget.color : AppTheme.cardBorder,
              width: _hovered ? 1.5 : 1,
            ),
            boxShadow: _hovered
                ? [BoxShadow(color: widget.color.withValues(alpha: 0.25), blurRadius: 20)]
                : null,
          ),
          child: Column(
            children: [
              Icon(widget.icon, color: widget.color, size: 40),
              const SizedBox(height: 12),
              Text(widget.label, style: AppTheme.heading(15, color: widget.color)),
              const SizedBox(height: 6),
              Text(
                widget.subtitle,
                style: AppTheme.body(12, color: AppTheme.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.gold.withValues(alpha: 0.03)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}