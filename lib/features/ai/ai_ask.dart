import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import 'ai_client.dart';
import 'ai_config.dart';
import 'ai_tools.dart';
import 'your_ai_screens.dart';

const _suggestions = [
  'This week in 3 lines',
  'Why did my score drop?',
  'What keeps slipping?',
  'Am I planning too much?',
  'My best days',
];

/// Opens an answer for [question], asking for consent the first time.
Future<void> openAiAnswer(
    BuildContext context, WidgetRef ref, String question) async {
  final q = question.trim();
  if (q.isEmpty) return;
  if (!ref.read(aiConfigProvider).consented) {
    final ok = await context.push<bool>('/insights/ai-consent');
    if (ok != true || !context.mounted) return;
  }
  await ref.read(aiConfigProvider.notifier).rememberQuestion(q);
  if (!context.mounted) return;
  context.push('/insights/ask', extra: q);
}

BoxDecoration _cardDecoration() => BoxDecoration(
      gradient: AppGradients.card,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(AppRadii.cardLarge),
    );

Widget _chip(String text, VoidCallback onTap) => Material(
      color: AppColors.surfaceElevated,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(text, style: AppTextStyles.bodySmall),
        ),
      ),
    );

class _AskField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback onSend;
  final bool enabled;

  const _AskField({
    required this.controller,
    required this.hint,
    required this.onSend,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadii.field),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: AppTextStyles.bodyMedium,
              decoration: InputDecoration(
                hintText: hint,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: enabled ? AppColors.accent : AppColors.track,
            borderRadius: BorderRadius.circular(AppRadii.control),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.control),
              onTap: enabled ? onSend : null,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.arrow_upward_rounded,
                    color: AppColors.onAccent, semanticLabel: 'Ask'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── The card at the top of Insights ─────────────────────────────────────────

class AskYourAiCard extends ConsumerStatefulWidget {
  const AskYourAiCard({super.key});

  @override
  ConsumerState<AskYourAiCard> createState() => _AskYourAiCardState();
}

class _AskYourAiCardState extends ConsumerState<AskYourAiCard> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _ask(String q) async {
    FocusScope.of(context).unfocus();
    await openAiAnswer(context, ref, q);
    if (mounted) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(aiConfigProvider);
    if (!cfg.loaded) return const SizedBox.shrink();

    final title = Row(
      children: [
        const Icon(Icons.auto_awesome_outlined,
            size: 18, color: AppColors.accentText),
        const SizedBox(width: 8),
        Expanded(child: Text('Ask your AI', style: AppTextStyles.headingSmall)),
        if (cfg.isReady)
          Text(cfg.provider.shortLabel,
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted)),
      ],
    );

    if (!cfg.isReady) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            const SizedBox(height: 8),
            Text(
              'Connect your own AI to ask questions about your history, like '
              '"How many days did I work out this month?"',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 14),
            AppButton.secondary(
              label: 'Set up Your AI',
              onPressed: () => context.push('/settings/your-ai'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          const SizedBox(height: 12),
          _AskField(
            controller: _controller,
            hint: 'How many days did I work out this month?',
            onSend: () => _ask(_controller.text),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _suggestions) _chip(s, () => _ask(s)),
            ],
          ),
          if (cfg.recentQuestions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('RECENT',
                style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textMuted, letterSpacing: 0.6)),
            const SizedBox(height: 4),
            for (final q in cfg.recentQuestions.take(3))
              InkWell(
                onTap: () => _ask(q),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      const Icon(Icons.history_rounded,
                          size: 16, color: AppColors.textMuted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(q,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 10),
          Text('Read only. Numbers are worked out on your phone.',
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

// ── Answer screen (a short conversation) ────────────────────────────────────

class _Turn {
  final String question;
  AiAnswer? answer;
  String? error;
  final List<AiToolCall> live = [];
  _Turn(this.question);
  bool get pending => answer == null && error == null;
}

class AiAnswerScreen extends ConsumerStatefulWidget {
  final String question;
  const AiAnswerScreen({super.key, required this.question});

  @override
  ConsumerState<AiAnswerScreen> createState() => _AiAnswerScreenState();
}

class _AiAnswerScreenState extends ConsumerState<AiAnswerScreen> {
  final _turns = <_Turn>[];
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  AiConversation? _convo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask(widget.question));
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _busy => _turns.isNotEmpty && _turns.last.pending;

  Future<void> _ask(String q, {_Turn? retry}) async {
    q = q.trim();
    if (q.isEmpty || _busy) return;
    final cfg = ref.read(aiConfigProvider);
    final turn = retry ?? _Turn(q);
    setState(() {
      if (retry == null) _turns.add(turn);
      turn
        ..error = null
        ..answer = null
        ..live.clear();
    });
    _scrollToEnd();

    final key = await ref.read(aiConfigProvider.notifier).readKey();
    if (key == null || key.isEmpty) {
      if (mounted) setState(() => turn.error = 'Add an API key in Your AI first.');
      return;
    }
    // A fresh copy of the data for each question, so it's never stale.
    final data = AiData.read(ref);
    final convo = _convo ??= AiConversation(
      config: cfg,
      tools: AiToolRunner(data),
      today: data.today,
    );
    convo.tools = AiToolRunner(data);
    try {
      final answer = await convo.ask(q, key, onCall: (c) {
        if (mounted) setState(() => turn.live.add(c));
      });
      if (mounted) setState(() => turn.answer = answer);
    } on AiException catch (e) {
      if (mounted) setState(() => turn.error = e.message);
    } catch (_) {
      if (mounted) setState(() => turn.error = 'Something went wrong. Try again.');
    }
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(aiConfigProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: AiHeader(title: 'Ask your AI'),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                children: [
                  for (final t in _turns) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(18),
                            topRight: Radius.circular(18),
                            bottomLeft: Radius.circular(18),
                            bottomRight: Radius.circular(4),
                          ),
                        ),
                        child: Text(t.question,
                            style: AppTextStyles.bodyMedium.copyWith(height: 1.45)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _AnswerCard(
                      turn: t,
                      onRetry: () => _ask(t.question, retry: t),
                    ),
                    const SizedBox(height: 20),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: _AskField(
                controller: _controller,
                hint: 'Ask a follow-up',
                enabled: !_busy,
                onSend: () {
                  final q = _controller.text;
                  _controller.clear();
                  _ask(q);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${cfg.provider.shortLabel} · ${cfg.effectiveModel} · AI can get things wrong',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerCard extends StatefulWidget {
  final _Turn turn;
  final VoidCallback onRetry;
  const _AnswerCard({required this.turn, required this.onRetry});

  @override
  State<_AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends State<_AnswerCard> {
  bool _showHow = false;

  /// Plain text with **bold** and "- " bullets.
  Widget _render(String text) {
    final base = AppTextStyles.bodyMedium.copyWith(height: 1.55);
    final lines = text.split('\n');
    final out = <Widget>[];
    for (final raw in lines) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        if (out.isNotEmpty) out.add(const SizedBox(height: 6));
        continue;
      }
      final bullet = RegExp(r'^\s*[-*•]\s+').firstMatch(line);
      final body = bullet == null ? line : line.substring(bullet.end);
      final spans = <TextSpan>[];
      final parts = body.split('**');
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].isEmpty) continue;
        spans.add(TextSpan(
          text: parts[i].replaceAll(RegExp(r'^#+\s*'), ''),
          style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w600) : null,
        ));
      }
      final rich = Text.rich(TextSpan(children: spans), style: base);
      out.add(bullet == null
          ? rich
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 9, right: 10, left: 2),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                        color: AppColors.accentText, shape: BoxShape.circle),
                  ),
                ),
                Expanded(child: rich),
              ],
            ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }

  String _stepLabel(AiToolCall c) {
    final a = c.args;
    return switch (c.name) {
      'get_today' => 'Looking at today',
      'find_activity' => 'Finding "${a['query'] ?? ''}"',
      'list_activities' => 'Looking through your routines and tasks',
      'get_routine_detail' => 'Reading ${a['name'] ?? 'the routine'}',
      'get_task_history' => 'Reading ${a['title'] ?? 'the task'}',
      'count_active_days' => 'Counting the days',
      'get_overview' => 'Reading your insights',
      'get_days' => 'Reading day by day',
      'compare_periods' => 'Comparing the two periods',
      _ => 'Reading your data',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.turn;
    final Widget child;
    if (t.pending) {
      child = Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              t.live.isEmpty ? 'Thinking…' : '${_stepLabel(t.live.last)}…',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      );
    } else if (t.error != null) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.error!,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary, height: 1.5)),
          const SizedBox(height: 10),
          AppButton.secondary(label: 'Try again', onPressed: widget.onRetry),
        ],
      );
    } else {
      final a = t.answer!;
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _render(a.text),
          if (a.usedSummary) ...[
            const SizedBox(height: 10),
            Text(
              "This model can't use tools, so it answered from a short summary of the last 30 days.",
              style: AppTextStyles.caption.copyWith(color: AppColors.warning),
            ),
          ],
          if (a.calls.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => setState(() => _showHow = !_showHow),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('How this was worked out',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.accentText)),
                    const SizedBox(width: 4),
                    Icon(
                        _showHow
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: AppColors.accentText),
                  ],
                ),
              ),
            ),
            if (_showHow)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Text(
                  '${a.calls.map((c) => c.label).join('\n')}\n'
                  'Counted on your phone from your own history.',
                  style: AppTextStyles.caption.copyWith(
                      fontFamily: 'monospace',
                      color: AppColors.textSecondary,
                      height: 1.7),
                ),
              ),
          ],
        ],
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }
}
