import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

class SickDayScreen extends StatefulWidget {
  const SickDayScreen({super.key});

  @override
  State<SickDayScreen> createState() => _SickDayScreenState();
}

class _SickDayScreenState extends State<SickDayScreen> {
  int _duration = 0; // 0=Today only, 1=Two days, 2=Three days
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sick day'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sick day mode', style: AppTextStyles.headingMedium),
              const SizedBox(height: 12),
              Text(
                'Today can be lighter.',
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Your expectations will be adjusted for recovery.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              const AppInfoCard(
                text:
                    'Only minimal completion is required while sick day is active.',
                icon: Icons.info_outline_rounded,
              ),
              const SizedBox(height: 28),

              // Duration section
              Text('Duration', style: AppTextStyles.headingSmall),
              const SizedBox(height: 12),
              _DurationOption(
                label: 'Today only',
                selected: _duration == 0,
                onTap: () => setState(() => _duration = 0),
              ),
              _DurationOption(
                label: 'Two days',
                selected: _duration == 1,
                onTap: () => setState(() => _duration = 1),
              ),
              _DurationOption(
                label: 'Three days',
                selected: _duration == 2,
                onTap: () => setState(() => _duration = 2),
              ),
              const SizedBox(height: 28),

              // Acknowledgement checkbox
              InkWell(
                onTap: () => setState(() => _understood = !_understood),
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: _understood
                            ? AppColors.accent
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(
                          color: _understood
                              ? AppColors.accent
                              : AppColors.border,
                          width: 1.5,
                        ),
                      ),
                      child: _understood
                          ? const Icon(Icons.check_rounded,
                              size: 14, color: AppColors.onAccent)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'I understand this mode is temporary.',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              AppButton(
                label: 'Enable mode',
                fullWidth: true,
                onPressed: _understood ? () => context.pop() : null,
              ),
              const SizedBox(height: 12),
              AppButton.ghost(
                label: 'Go back',
                fullWidth: true,
                onPressed: () => context.pop(),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _DurationOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DurationOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.accent : AppColors.border,
                  width: 1.5,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.accent,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Text(label, style: AppTextStyles.bodyLarge),
          ],
        ),
      ),
    );
  }
}
