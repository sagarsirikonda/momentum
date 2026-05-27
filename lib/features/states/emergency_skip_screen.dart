import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class EmergencySkipScreen extends StatefulWidget {
  const EmergencySkipScreen({super.key});

  @override
  State<EmergencySkipScreen> createState() => _EmergencySkipScreenState();
}

class _EmergencySkipScreenState extends State<EmergencySkipScreen> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency skip'),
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
              Text('Emergency skip', style: AppTextStyles.headingMedium),
              const SizedBox(height: 12),
              Text(
                'Some days require stepping away.',
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'This will pause today without affecting your streak.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 32),
              InkWell(
                onTap: () => setState(() => _understood = !_understood),
                borderRadius: BorderRadius.circular(4),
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
                              size: 14, color: AppColors.background)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'I understand this is for exceptional situations only.',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              AppButton(
                label: 'Skip today',
                fullWidth: true,
                onPressed: _understood
                    ? () => context.pop()
                    : null,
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
