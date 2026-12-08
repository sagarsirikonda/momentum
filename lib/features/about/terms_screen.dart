import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Section(
                title: 'Acceptance of Terms',
                body:
                    'By accessing or using Momentum, you agree to be bound by these Terms and Conditions. If you do not agree to all terms stated here, you may not use this application. Your continued use of the app constitutes acceptance of any updates to these terms.',
              ),
              _Section(
                title: 'Modification of Terms',
                body:
                    'Momentum reserves the right to modify these terms at any time. Changes will be communicated through the app or via the email address associated with your account. It is your responsibility to review these terms periodically. Continued use of the application after changes constitutes your consent to the revised terms.',
              ),
              _Section(
                title: 'User Responsibilities',
                body:
                    'You are responsible for maintaining the confidentiality of your account credentials and for all activity that occurs under your account. You agree not to use the application for any unlawful purpose or in any way that could damage, disable, or impair the service. You must not attempt to gain unauthorized access to any part of the application or its related systems.',
              ),
              _Section(
                title: 'Termination',
                body:
                    'Momentum reserves the right to suspend or terminate your access to the application at any time, with or without cause, and with or without notice. Upon termination, your right to use the application will immediately cease. All provisions of these terms which by their nature should survive termination shall survive, including ownership provisions, warranty disclaimers, and limitations of liability.',
              ),
              _Section(
                title: 'Governing Law',
                body:
                    'These Terms and Conditions shall be governed by and construed in accordance with applicable laws. Any disputes arising under or in connection with these terms shall be subject to the exclusive jurisdiction of the competent courts. If any provision of these terms is found to be unenforceable, the remaining provisions will continue in full force and effect.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String body;

  const _Section({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.headingSmall),
          const SizedBox(height: 8),
          Text(
            body,
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
