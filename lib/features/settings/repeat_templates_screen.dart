import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/repeat_template_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

class RepeatTemplatesScreen extends ConsumerWidget {
  const RepeatTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(repeatTemplatesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Repeat templates', style: AppTextStyles.headingSmall),
        elevation: 0,
      ),
      body: templates.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Text(
                  'No repeat templates yet.\nEnable "Repeat this task" when creating a task.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: templates.length,
              separatorBuilder: (_, __) =>
                  const Divider(color: AppColors.border, height: 1),
              itemBuilder: (_, i) {
                final t = templates[i];
                return _TemplateRow(template: t);
              },
            ),
    );
  }
}

class _TemplateRow extends ConsumerWidget {
  final RepeatTemplate template;
  const _TemplateRow({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () => _openEditor(context, template),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(template.title, style: AppTextStyles.bodyLarge),
                      if (template.isPaused) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text('Paused',
                              style: AppTextStyles.caption
                                  .copyWith(color: AppColors.textMuted)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    template.reminderHour == null
                        ? template.scheduleLabel
                        : '${template.scheduleLabel} · ${TimeOfDay(hour: template.reminderHour!, minute: template.reminderMinute ?? 0).format(context)}',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  if (template.consecutiveSkips > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Skipped ${template.consecutiveSkips}× in a row',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined,
                  color: AppColors.textSecondary, size: 20),
              tooltip: 'Edit',
              onPressed: () => _openEditor(context, template),
            ),
            // Pause / resume toggle
            IconButton(
              icon: Icon(
                template.isPaused
                    ? Icons.play_circle_outline_rounded
                    : Icons.pause_circle_outline_rounded,
                color: AppColors.textSecondary,
                size: 22,
              ),
              tooltip: template.isPaused ? 'Resume' : 'Pause',
              onPressed: () async {
                final updated = template.copyWith(isPaused: !template.isPaused);
                await ref
                    .read(repeatTemplatesProvider.notifier)
                    .updateTemplate(updated);
              },
            ),
            // Delete
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.error, size: 20),
              tooltip: 'Delete',
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text('Delete template?', style: AppTextStyles.headingSmall),
        content: Text(
          'Future suggestions for "${template.title}" will stop. Past task instances are unaffected.',
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context, rootNavigator: true).pop();
              await ref
                  .read(repeatTemplatesProvider.notifier)
                  .deleteTemplate(template.id);
            },
            child: Text('Delete',
                style:
                    AppTextStyles.labelLarge.copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

// ── Edit template ─────────────────────────────────────────────────────────────

void _openEditor(BuildContext context, RepeatTemplate template) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (_) => _TemplateEditor(template: template),
  );
}

/// Edits the template only. Tasks already added from it (e.g. today's) keep
/// their own title and time, so a one-day change is made on that task instead.
class _TemplateEditor extends ConsumerStatefulWidget {
  final RepeatTemplate template;
  const _TemplateEditor({required this.template});

  @override
  ConsumerState<_TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends ConsumerState<_TemplateEditor> {
  late final _title = TextEditingController(text: widget.template.title);
  late final _notes = TextEditingController(text: widget.template.notes ?? '');
  late TaskEffort _effort = widget.template.effort;
  late RepeatSchedule _schedule = widget.template.schedule;
  late final Set<int> _weekdays = Set<int>.from(widget.template.weekdays);
  late TimeOfDay? _time = widget.template.reminderHour == null
      ? null
      : TimeOfDay(
          hour: widget.template.reminderHour!,
          minute: widget.template.reminderMinute ?? 0);

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().isNotEmpty &&
      (_schedule == RepeatSchedule.daily || _weekdays.isNotEmpty);

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final t = widget.template;
    final notes = _notes.text.trim();
    final updated = RepeatTemplate(
      id: t.id,
      title: _title.text.trim().replaceAll(RegExp(r'\s+'), ' '),
      notes: notes.isEmpty ? null : notes,
      effort: _effort,
      schedule: _schedule,
      weekdays: _schedule == RepeatSchedule.daily ? const {} : _weekdays,
      isPaused: t.isPaused,
      consecutiveSkips: t.consecutiveSkips,
      createdAt: t.createdAt,
      reminderHour: _time?.hour,
      reminderMinute: _time?.minute,
    );
    await ref.read(repeatTemplatesProvider.notifier).updateTemplate(updated);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: AppTextStyles.labelMedium
                .copyWith(color: AppColors.textSecondary)),
      );

  @override
  Widget build(BuildContext context) {
    const days = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Edit repeating task', style: AppTextStyles.headingSmall),
              const SizedBox(height: 4),
              Text(
                'Applies from the next suggestion. A task already on Today keeps its own time.',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              AppTextField(
                label: 'Task title',
                controller: _title,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Notes',
                hint: 'Optional details...',
                controller: _notes,
                maxLines: 3,
              ),
              const SizedBox(height: 20),
              _label('Effort required'),
              Row(children: [
                for (final (e, l) in const [
                  (TaskEffort.low, 'Low'),
                  (TaskEffort.medium, 'Medium'),
                  (TaskEffort.high, 'High'),
                ]) ...[
                  if (e != TaskEffort.low) const SizedBox(width: 8),
                  _Chip(
                      label: l,
                      selected: _effort == e,
                      onTap: () => setState(() => _effort = e)),
                ],
              ]),
              const SizedBox(height: 20),
              _label('Repeat'),
              Row(children: [
                _Chip(
                  label: 'Daily',
                  selected: _schedule == RepeatSchedule.daily,
                  onTap: () => setState(() => _schedule = RepeatSchedule.daily),
                ),
                const SizedBox(width: 8),
                _Chip(
                  label: 'Select days',
                  selected: _schedule == RepeatSchedule.weekdays,
                  onTap: () =>
                      setState(() => _schedule = RepeatSchedule.weekdays),
                ),
              ]),
              if (_schedule == RepeatSchedule.weekdays) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      _DayDot(
                        label: days[d - 1],
                        selected: _weekdays.contains(d),
                        onTap: () => setState(() {
                          if (!_weekdays.remove(d)) _weekdays.add(d);
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              _label('Reminder'),
              Row(children: [
                _Chip(
                  label: _time == null ? 'Set time' : _time!.format(context),
                  selected: _time != null,
                  onTap: _pickTime,
                ),
                if (_time != null) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: () => setState(() => _time = null),
                    child: Text('Remove',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.textSecondary)),
                  ),
                ],
              ]),
              const SizedBox(height: 28),
              AppButton(
                label: 'Save',
                fullWidth: true,
                onPressed: _valid ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Chip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentWash : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color:
                selected ? AppColors.accentSoftText : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DayDot(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          shape: BoxShape.circle,
          border:
              Border.all(color: selected ? AppColors.accent : AppColors.border),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            fontSize: 11,
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
