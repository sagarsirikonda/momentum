import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_components.dart';
import 'ai_client.dart';
import 'ai_config.dart';

// ── Shared bits ─────────────────────────────────────────────────────────────

class AiHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const AiHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const SizedBox(width: 2),
        Expanded(child: Text(title, style: AppTextStyles.displayMedium)),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class AiLabel extends StatelessWidget {
  final String text;
  const AiLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Text(text.toUpperCase(),
            style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textMuted, letterSpacing: 0.6)),
      );
}

class AiTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final Color? titleColor;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool chevron;

  const AiTile({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.titleColor,
    this.onTap,
    this.trailing,
    this.chevron = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppTextStyles.bodyLarge.copyWith(
                            color: titleColor ?? AppColors.textPrimary)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!,
                          style: AppTextStyles.bodySmall.copyWith(
                              color: subtitleColor ?? AppColors.textSecondary,
                              height: 1.4)),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
              if (chevron)
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class AiNote extends StatelessWidget {
  final IconData icon;
  final String text;
  const AiNote(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentWash,
        border: Border.all(color: AppColors.accentBorder),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.accentSoftText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.accentSoftText, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

// ── Settings › Your AI ──────────────────────────────────────────────────────

class YourAiScreen extends ConsumerStatefulWidget {
  const YourAiScreen({super.key});

  @override
  ConsumerState<YourAiScreen> createState() => _YourAiScreenState();
}

class _YourAiScreenState extends ConsumerState<YourAiScreen> {
  String? _testText;
  Color? _testColor;
  bool _testing = false;

  Future<void> _test() async {
    final cfg = ref.read(aiConfigProvider);
    final key = await ref.read(aiConfigProvider.notifier).readKey();
    if (key == null || key.isEmpty) {
      setState(() {
        _testText = 'Add an API key first';
        _testColor = AppColors.warning;
      });
      return;
    }
    setState(() {
      _testing = true;
      _testText = 'Checking…';
      _testColor = AppColors.textSecondary;
    });
    try {
      final status = await AiConversation.test(cfg, key);
      if (!mounted) return;
      setState(() {
        _testText = status;
        _testColor = AppColors.success;
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _testText = e.message;
        _testColor = AppColors.error;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _editKey() async {
    final cfg = ref.read(aiConfigProvider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet))),
      builder: (_) => _KeySheet(provider: cfg.provider),
    );
    if (saved == true && mounted) {
      setState(() => _testText = null);
    }
  }

  Future<void> _editUrl() async {
    final cfg = ref.read(aiConfigProvider);
    final controller = TextEditingController(text: cfg.customBaseUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Base URL', style: AppTextStyles.headingSmall),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration:
                  const InputDecoration(hintText: 'https://openrouter.ai/api/v1'),
            ),
            const SizedBox(height: 10),
            Text(
              'HTTPS only, OpenAI-compatible (OpenRouter, Ollama, LM Studio and others).',
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Save')),
        ],
      ),
    );
    if (url == null) return;
    if (!AiConfig.isValidBaseUrl(url)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Use a full https:// address')));
      return;
    }
    await ref.read(aiConfigProvider.notifier).setCustomBaseUrl(url);
  }

  Future<void> _removeKey() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Remove key?', style: AppTextStyles.headingSmall),
        content: Text(
          'The ${ref.read(aiConfigProvider).provider.shortLabel} key is deleted from this phone. You can add it again any time.',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(aiConfigProvider.notifier).removeKey();
      if (mounted) setState(() => _testText = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(userSettingsProvider).isPro;
    final cfg = ref.watch(aiConfigProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const AiHeader(
              title: 'Your AI',
              trailing: AppTag('PRO', tone: TagTone.violet),
            ),
            const SizedBox(height: 14),
            const AiNote(
              Icons.lock_outline_rounded,
              'Your data goes straight from this phone to the provider you choose, '
              'with your own key. Momentum has no server in between and never sees it.',
            ),
            if (!isPro) ...[
              const SizedBox(height: 20),
              Text(
                'Your AI is part of Pro. Ask questions about your own history in Insights.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 14),
              AppButton(
                label: 'Get Pro',
                fullWidth: true,
                onPressed: () => context.push('/settings/subscription'),
              ),
            ] else ...[
              const AiLabel('Connection'),
              GroupCard(children: [
                AiTile(
                  title: 'Provider',
                  subtitle: cfg.provider.label,
                  chevron: true,
                  onTap: () async {
                    await context.push('/settings/your-ai/provider');
                    if (mounted) setState(() => _testText = null);
                  },
                ),
                if (cfg.provider == AiProvider.custom)
                  AiTile(
                    title: 'Base URL',
                    subtitle: cfg.customBaseUrl.isEmpty
                        ? 'Not set'
                        : cfg.customBaseUrl,
                    subtitleColor: cfg.customBaseUrl.isEmpty
                        ? AppColors.warning
                        : null,
                    chevron: true,
                    onTap: _editUrl,
                  ),
                AiTile(
                  title: 'API key',
                  subtitle: !cfg.loaded
                      ? '…'
                      : cfg.hasKey
                          ? '••••••••${cfg.keyTail ?? ''} · stored on this phone'
                          : 'Not set',
                  subtitleColor: cfg.loaded && !cfg.hasKey
                      ? AppColors.warning
                      : null,
                  onTap: _editKey,
                  trailing: Text(cfg.hasKey ? 'Change' : 'Add',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: AppColors.accentText)),
                ),
                AiTile(
                  title: 'Model',
                  subtitle: cfg.effectiveModel.isEmpty
                      ? 'Not set'
                      : cfg.effectiveModel,
                  subtitleColor:
                      cfg.effectiveModel.isEmpty ? AppColors.warning : null,
                  chevron: true,
                  onTap: () async {
                    await context.push('/settings/your-ai/model');
                    if (mounted) setState(() => _testText = null);
                  },
                ),
                AiTile(
                  title: 'Test connection',
                  subtitle: _testText ?? 'Check provider, model and key',
                  subtitleColor: _testColor,
                  onTap: _testing ? null : _test,
                  trailing: _testing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.accent),
                        )
                      : null,
                ),
              ]),
              const AiLabel('Privacy'),
              GroupCard(children: [
                AiTile(
                  title: 'What gets sent',
                  subtitle: 'What your AI can see, and where it goes',
                  chevron: true,
                  onTap: () => context.push('/insights/ai-consent?view=1'),
                ),
                if (cfg.recentQuestions.isNotEmpty)
                  AiTile(
                    title: 'Clear recent questions',
                    subtitle: 'Only your questions are kept, never answers',
                    onTap: () =>
                        ref.read(aiConfigProvider.notifier).clearRecent(),
                  ),
                if (cfg.hasKey)
                  AiTile(
                    title: 'Remove key from this phone',
                    titleColor: AppColors.error,
                    onTap: _removeKey,
                  ),
              ]),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Usage is billed by your provider to your own account. Groq and Gemini have free tiers.',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textMuted, height: 1.5),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KeySheet extends ConsumerStatefulWidget {
  final AiProvider provider;
  const _KeySheet({required this.provider});

  @override
  ConsumerState<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends ConsumerState<_KeySheet> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _controller.text.trim();
    if (key.isEmpty) return;
    await ref.read(aiConfigProvider.notifier).saveKey(key);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${widget.provider.shortLabel} API key',
              style: AppTextStyles.headingMedium),
          const SizedBox(height: 6),
          Text('Get one at ${widget.provider.keyHint}.',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: InputDecoration(
              hintText: 'Paste your key',
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show key' : 'Hide key',
                icon: Icon(_obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 10),
          Text(
            'Stored only on this phone, in Android\'s secure storage. Never synced or backed up by Momentum.',
            style: AppTextStyles.caption
                .copyWith(color: AppColors.textMuted, height: 1.45),
          ),
          const SizedBox(height: 18),
          AppButton(label: 'Save key', fullWidth: true, onPressed: _save),
        ],
      ),
    );
  }
}

// ── Provider picker ─────────────────────────────────────────────────────────

class AiProviderScreen extends ConsumerStatefulWidget {
  const AiProviderScreen({super.key});

  @override
  ConsumerState<AiProviderScreen> createState() => _AiProviderScreenState();
}

class _AiProviderScreenState extends ConsumerState<AiProviderScreen> {
  late AiProvider _picked = ref.read(aiConfigProvider).provider;
  late final _url =
      TextEditingController(text: ref.read(aiConfigProvider).customBaseUrl);

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    final n = ref.read(aiConfigProvider.notifier);
    if (_picked == AiProvider.custom) {
      if (!AiConfig.isValidBaseUrl(_url.text)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Enter a full https:// base URL')));
        return;
      }
      await n.setCustomBaseUrl(_url.text);
    }
    await n.setProvider(_picked);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  const AiHeader(title: 'Provider'),
                  const SizedBox(height: 14),
                  GroupCard(children: [
                    for (final p in AiProvider.values)
                      AiTile(
                        title: p.label,
                        subtitle: p.note,
                        onTap: () => setState(() => _picked = p),
                        trailing: Icon(
                          _picked == p
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: _picked == p
                              ? AppColors.accent
                              : AppColors.checkboxBorder,
                          semanticLabel: _picked == p ? 'Selected' : null,
                        ),
                      ),
                  ]),
                  if (_picked == AiProvider.custom) ...[
                    const AiLabel('Base URL (OpenAI-compatible)'),
                    TextField(
                      controller: _url,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                          hintText: 'https://openrouter.ai/api/v1'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'HTTPS only. Works with OpenRouter, Ollama, LM Studio and others. '
                      "If the model can't use tools, Momentum sends a short summary instead.",
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textMuted, height: 1.45),
                    ),
                  ] else ...[
                    const SizedBox(height: 14),
                    Text(
                      'Starts with ${_picked.defaultModel}. You can pick another model after.',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textMuted, height: 1.45),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: AppButton(
                  label: 'Use ${_picked.shortLabel}',
                  fullWidth: true,
                  onPressed: _use),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Model picker ────────────────────────────────────────────────────────────

class AiModelScreen extends ConsumerStatefulWidget {
  const AiModelScreen({super.key});

  @override
  ConsumerState<AiModelScreen> createState() => _AiModelScreenState();
}

class _AiModelScreenState extends ConsumerState<AiModelScreen> {
  late final _controller =
      TextEditingController(text: ref.read(aiConfigProvider).effectiveModel);
  List<String>? _models;
  String? _error;
  bool _loading = false;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cfg = ref.read(aiConfigProvider);
    final key = await ref.read(aiConfigProvider.notifier).readKey();
    if (key == null || key.isEmpty) {
      setState(() => _error = 'Add an API key to see this provider\'s models.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await AiConversation.listModels(cfg, key);
      if (mounted) setState(() => _models = list);
    } on AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(String model) async {
    if (model.trim().isEmpty) return;
    await ref.read(aiConfigProvider.notifier).setModel(model);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(aiConfigProvider);
    final shown = (_models ?? const <String>[])
        .where((m) => _filter.isEmpty || m.toLowerCase().contains(_filter))
        .take(80)
        .toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const AiHeader(title: 'Model'),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autocorrect: false,
              decoration: InputDecoration(
                hintText: cfg.provider.defaultModel.isEmpty
                    ? 'Model name'
                    : cfg.provider.defaultModel,
                suffixIcon: IconButton(
                  tooltip: 'Use this model',
                  icon: const Icon(Icons.check_rounded),
                  onPressed: () => _save(_controller.text),
                ),
              ),
              onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
              onSubmitted: _save,
            ),
            const SizedBox(height: 8),
            Text(
              'Type any model name, or pick one below. Larger models give better reviews.',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textMuted, height: 1.45),
            ),
            AiLabel('From ${cfg.provider.shortLabel}'),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.accent)),
              )
            else if (_error != null)
              Text(_error!,
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary))
            else if (shown.isEmpty)
              Text('No models to show.',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary))
            else
              GroupCard(children: [
                for (final m in shown)
                  AiTile(
                    title: m,
                    onTap: () => _save(m),
                    trailing: m == cfg.effectiveModel
                        ? const Icon(Icons.check_rounded,
                            color: AppColors.accent, semanticLabel: 'Current')
                        : null,
                  ),
              ]),
          ],
        ),
      ),
    );
  }
}

// ── What gets sent (first-time consent, also readable from settings) ───────

class AiConsentScreen extends ConsumerWidget {
  /// From settings: just explains, no buttons to accept.
  final bool viewOnly;
  const AiConsentScreen({super.key, this.viewOnly = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = ref.watch(aiConfigProvider).provider;
    final name = provider == AiProvider.custom ? 'your provider' : provider.label;

    Widget point(String n, String bold, String rest) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                child: Text(n,
                    style: AppTextStyles.labelLarge
                        .copyWith(color: AppColors.accentText)),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '$bold ',
                        style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500)),
                    TextSpan(text: rest),
                  ]),
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary, height: 1.5),
                ),
              ),
            ],
          ),
        );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  AiHeader(title: viewOnly ? 'What gets sent' : ''),
                  const SizedBox(height: 8),
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.accentWash,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                    ),
                    child: const Icon(Icons.verified_user_outlined,
                        color: AppColors.accentText),
                  ),
                  const SizedBox(height: 14),
                  Text('Before you ask your AI',
                      style: AppTextStyles.displayMedium),
                  const SizedBox(height: 18),
                  point('1', 'Only what a question needs.',
                      'Task and routine names with their totals and day-by-day results for the dates you ask about. Never notes, never your whole history at once.'),
                  point('2', 'Straight to $name.',
                      'Sent from this phone with your key, under your own account and their terms. Momentum never sees it.'),
                  point('3', 'Read only.',
                      'Your AI can look, never add, change or delete anything.'),
                  const SizedBox(height: 4),
                  Text('EXAMPLE OF WHAT\'S SENT',
                      style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textMuted, letterSpacing: 0.6)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(AppRadii.field),
                    ),
                    child: Text(
                      'get_routine_detail("Workout",\n'
                      '  from: 2026-11-18, to: 2026-12-22)\n'
                      '→ { scheduledDays: 30,\n'
                      '    loggedDays: 22,\n'
                      '    avgMinutes: 41, goalMinutes: 45 }',
                      style: AppTextStyles.bodySmall.copyWith(
                          fontFamily: 'monospace',
                          color: AppColors.textSecondary,
                          height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
            if (!viewOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  children: [
                    AppButton(
                      label: 'I understand',
                      fullWidth: true,
                      onPressed: () async {
                        await ref
                            .read(aiConfigProvider.notifier)
                            .setConsented(true);
                        if (context.mounted) context.pop(true);
                      },
                    ),
                    const SizedBox(height: 6),
                    AppButton.ghost(
                      label: 'Not now',
                      fullWidth: true,
                      onPressed: () => context.pop(false),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
