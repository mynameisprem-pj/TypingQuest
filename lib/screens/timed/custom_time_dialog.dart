import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class CustomTimeDialog extends StatefulWidget {
  final int initialMinutes, initialSeconds;
  final void Function(int minutes, int seconds) onConfirm;

  const CustomTimeDialog({super.key,
    required this.initialMinutes,
    required this.initialSeconds,
    required this.onConfirm,
  });

  @override
  State<CustomTimeDialog> createState() => _CustomTimeDialogState();
}

class _CustomTimeDialogState extends State<CustomTimeDialog> {
  late int _minutes, _seconds;

  @override
  void initState() {
    super.initState();
    _minutes = widget.initialMinutes;
    _seconds = widget.initialSeconds;
  }

  bool   get _valid   => (_minutes * 60 + _seconds) >= 10;
  String get _preview {
    final total = _minutes * 60 + _seconds;
    if (total < 60)    return '${total}s';
    if (_seconds == 0) return '$_minutes min';
    return '$_minutes min ${_seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding:    const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:        AppTheme.lavender.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.tune_rounded,
                    color: AppTheme.lavender, size: 20),
              ),
              const SizedBox(width: 12),
              Text('Custom Time', style: AppTheme.heading(18)),
            ]),
            const SizedBox(height: 6),
            Text('Set your own practice duration.',
                style: AppTheme.body(13, color: AppTheme.textSecondary)),
            const SizedBox(height: 24),
            _PickerRow(
                label: 'Minutes', value: _minutes, min: 0, max: 99,
                onChanged: (v) => setState(() => _minutes = v)),
            const SizedBox(height: 16),
            _PickerRow(
                label: 'Seconds', value: _seconds, min: 0, max: 59,
                step: 5,
                onChanged: (v) => setState(() => _seconds = v)),
            const SizedBox(height: 20),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width:    double.infinity,
              padding:  const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: _valid
                    ? AppTheme.lavender.withValues(alpha: 0.1)
                    : AppTheme.error.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _valid
                      ? AppTheme.lavender.withValues(alpha: 0.4)
                      : AppTheme.error.withValues(alpha: 0.3),
                ),
              ),
              child: Column(children: [
                Text(
                  _valid ? _preview : 'Too short',
                  style: AppTheme.heading(26,
                      color: _valid ? AppTheme.lavender : AppTheme.error),
                  textAlign: TextAlign.center,
                ),
                Text(
                  _valid ? 'duration selected' : 'minimum is 10 seconds',
                  style: AppTheme.body(11, color: AppTheme.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textSecondary,
                    side: const BorderSide(color: AppTheme.cardBorder),
                    padding:
                        const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: Text('Cancel', style: AppTheme.body(14)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _valid
                      ? () {
                          Navigator.pop(context);
                          widget.onConfirm(_minutes, _seconds);
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.lavender,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    disabledBackgroundColor: AppTheme.cardBorder,
                    elevation: 0,
                  ),
                  child: Text('Start',
                      style: AppTheme.body(14,
                          weight: FontWeight.bold)),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

// ── Stepper row ───────────────────────────────────────────────────────────────

class _PickerRow extends StatelessWidget {
  final String label;
  final int value, min, max, step;
  final void Function(int) onChanged;

  const _PickerRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      SizedBox(
        width: 72,
        child: Text(label,
            style: AppTheme.body(14, color: AppTheme.textSecondary)),
      ),
      const Spacer(),
      _StepBtn(
          icon: Icons.remove_rounded,
          enabled: value > min,
          onTap: () => onChanged((value - step).clamp(min, max))),
      const SizedBox(width: 16),
      SizedBox(
        width: 52,
        child: Text(
          value.toString().padLeft(2, '0'),
          style:     AppTheme.heading(28, color: AppTheme.textPrimary),
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(width: 16),
      _StepBtn(
          icon: Icons.add_rounded,
          enabled: value < max,
          onTap: () => onChanged((value + step).clamp(min, max))),
    ]);
  }
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  const _StepBtn({required this.icon, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width:  38,
          height: 38,
          decoration: BoxDecoration(
            color: enabled
                ? AppTheme.primary.withValues(alpha: 0.1)
                : AppTheme.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: enabled
                  ? AppTheme.primary.withValues(alpha: 0.3)
                  : AppTheme.cardBorder,
            ),
          ),
          child: Icon(icon, size: 20,
              color: enabled ? AppTheme.primary : AppTheme.textMuted),
        ),
      );
}