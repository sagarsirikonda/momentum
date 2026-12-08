import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy'),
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
                title: 'Information Collection',
                body:
                    'Momentum collects information you provide directly, such as account details and usage preferences. We also collect data generated through your use of the app, including task records, routine logs, scores, and streaks. This information is used solely to provide and improve the service.',
              ),
              _Section(
                title: 'Use of Information',
                body:
                    'The information we collect is used to operate and maintain the application, personalise your experience, calculate scores and streaks, and send relevant notifications. We do not use your data for advertising purposes or sell it to third parties.',
              ),
              _Section(
                title: 'Data Storage',
                body:
                    'Your data is stored securely on your device and, where applicable, on protected servers. We take reasonable precautions to protect your information from unauthorised access, disclosure, alteration, or destruction. Stored data is retained for as long as your account remains active or as needed to provide services.',
              ),
              _Section(
                title: 'Data Sharing',
                body:
                    'We do not share your personal information with third parties except as necessary to operate the service, comply with legal obligations, or protect the rights and safety of our users. Any third-party service providers we engage are bound by confidentiality obligations and may only use your data as directed by us.',
              ),
              _Section(
                title: 'User Rights',
                body:
                    'You have the right to access, correct, or delete the personal data we hold about you at any time through the app settings. You may also request a copy of your data using the export feature. Requests to delete your account and all associated data are processed promptly upon confirmation.',
              ),
              _Section(
                title: 'Changes to Policy',
                body:
                    'We may update this Privacy Policy from time to time. When we do, we will revise the updated date at the top of this page and, where appropriate, notify you via the app or email. We encourage you to review this policy periodically to stay informed about how we protect your information.',
              ),
              _Section(
                title: 'Contact Us',
                body:
                    'If you have any questions or concerns about this Privacy Policy or the way we handle your data, please contact us through the support section of the application. We are committed to addressing your concerns promptly and transparently.',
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
