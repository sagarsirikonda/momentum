import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/purchase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  ProductDetails? _product;
  bool _loadingProduct = true;
  bool _purchasing = false;
  bool _restoring = false;
  StreamSubscription<String>? _errorSub;

  @override
  void initState() {
    super.initState();
    _errorSub = PurchaseService.instance.errors.listen(_showError);
    _fetchProduct();
  }

  @override
  void dispose() {
    _errorSub?.cancel();
    super.dispose();
  }

  Future<void> _fetchProduct() async {
    final product = await PurchaseService.instance.fetchProduct();
    if (mounted) setState(() { _product = product; _loadingProduct = false; });
  }

  Future<void> _buy() async {
    final product = _product;
    if (product == null) return;
    setState(() => _purchasing = true);
    try {
      await PurchaseService.instance.buy(product);
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _restoring = true);
    try {
      await PurchaseService.instance.restore();
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: AppTextStyles.bodyMedium),
        backgroundColor: AppColors.surfaceElevated,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingsProvider);
    final isPro = settings.isPro;
    final validUntil = settings.proValidUntil;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Pro',
          style: AppTextStyles.labelLarge
              .copyWith(color: AppColors.textSecondary),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status
              Text('Your access', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              _StatusChip(isPro: isPro),
              if (!isPro) ...[
                const SizedBox(height: 8),
                Text(
                  'Unlock deeper insights and extended history.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
              if (isPro && validUntil != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Valid until: ${DateFormat('d MMM yyyy').format(validUntil)}',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: 32),

              // Features
              Text('What you get', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              const _FeatureItem(
                text: 'Extended history — all time access',
                sublabel: 'Free plan limited to this week & this month',
              ),
              const _FeatureItem(
                text: 'Insights screen',
                sublabel: 'Patterns, trends and weekly breakdowns — coming soon',
              ),
              const SizedBox(height: 32),

              // Purchase section — hidden when already Pro
              if (!isPro) ...[
                Text('One-time purchase', style: AppTextStyles.labelLarge),
                const SizedBox(height: 8),
                Text(
                  'Pay once, own it forever. No subscription.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),

                if (_loadingProduct)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: CircularProgressIndicator(
                        color: AppColors.accent,
                        strokeWidth: 2,
                      ),
                    ),
                  )
                else if (_product == null)
                  AppCard(
                    child: Text(
                      'Store unavailable. Make sure you are connected and try again.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  )
                else ...[
                  AppButton(
                    label: _purchasing
                        ? 'Processing...'
                        : 'Get lifetime Pro — ${_product!.price}',
                    fullWidth: true,
                    isLoading: _purchasing,
                    onPressed: _purchasing ? null : _buy,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: _restoring ? null : _restore,
                      child: Text(
                        _restoring ? 'Restoring...' : 'Restore purchase',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],

              if (isPro) ...[
                AppCard(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.accent,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'All Pro features are unlocked.',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Supporting widgets ────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  final bool isPro;
  const _StatusChip({required this.isPro});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isPro
            ? AppColors.accent.withValues(alpha: 0.15)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isPro ? AppColors.accent : AppColors.border,
        ),
      ),
      child: Text(
        isPro ? 'Pro active' : 'Free',
        style: AppTextStyles.labelMedium.copyWith(
          color: isPro ? AppColors.accent : AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _FeatureItem extends StatelessWidget {
  final String text;
  final String sublabel;
  const _FeatureItem({required this.text, required this.sublabel});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_rounded, size: 16, color: AppColors.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: AppTextStyles.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  sublabel,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
