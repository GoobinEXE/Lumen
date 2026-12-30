import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../unstuck_assistant/presentation/unstuck_sheet.dart';
import '../domain/task_item.dart';
import '../domain/task_period.dart';
import 'task_providers.dart';

/// Modo "Uma coisa só" (TSK04): só a tarefa, os micro-passos e o Concluir.
/// A marcação dos passos fica nesta tela; a tarefa grava no Concluir.
class TaskFocusScreen extends ConsumerStatefulWidget {
  const TaskFocusScreen({super.key, required this.taskId});

  final String taskId;

  @override
  ConsumerState<TaskFocusScreen> createState() => _TaskFocusScreenState();
}

class _TaskFocusScreenState extends ConsumerState<TaskFocusScreen> {
  final Set<int> _doneSteps = {};
  bool _saving = false;

  Future<void> _complete(TaskItem task) async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final l10n = ref.read(appLocalizationsProvider);
    if (!TaskPeriod.isCompletedInCurrentPeriod(
      task,
      ref.read(lumenTodayProvider),
    )) {
      await ref.read(tasksListProvider.notifier).toggleComplete(task);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    showGlassToast(context, l10n.taskFocusDone);
  }

  /// Des-Trava com esta tarefa e o primeiro micro-passo ainda não marcado.
  void _openUnstuck(TaskItem task) {
    String? firstPart;
    for (var i = 0; i < task.microSteps.length; i++) {
      if (_doneSteps.contains(i)) continue;
      firstPart = task.microSteps[i];
      break;
    }
    UnstuckSheet.show(context, taskTitle: task.title, firstPart: firstPart);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final muted = AppColors.mutedText(isDark);
    final tasks = ref.watch(tasksListProvider).valueOrNull ?? const [];
    TaskItem? task;
    for (final t in tasks) {
      if (t.id == widget.taskId) task = t;
    }

    return GlassScaffold(
      appBar: GlassAppBar(title: Text(l10n.taskFocusTitle)),
      body: SafeArea(
        top: false,
        child: task == null
            ? Center(child: Text(l10n.taskFocusMissing))
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  AppSpacing.screenV,
                  AppSpacing.screenH,
                  AppSpacing.section,
                ),
                children: [
                  const SizedBox(height: 24),
                  Icon(AppIcons.focusTarget, size: 40, color: accent),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text(
                      task.title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    task.microSteps.isEmpty
                        ? l10n.taskFocusNoSteps
                        : l10n.taskFocusStepsHint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                  const SizedBox(height: AppSpacing.section),
                  for (var i = 0; i < task.microSteps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassSurface(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: CheckboxListTile(
                          value: _doneSteps.contains(i),
                          activeColor: AppColors.primary,
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            task.microSteps[i],
                            style: TextStyle(
                              decoration: _doneSteps.contains(i)
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          onChanged: (_) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (!_doneSteps.remove(i)) _doneSteps.add(i);
                            });
                          },
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.section),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : () => _complete(task!),
                      icon: const Icon(AppIcons.check),
                      label: Text(l10n.taskFocusComplete),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, kMinTapTarget),
                      ),
                      onPressed: () => _openUnstuck(task!),
                      icon: const Icon(AppIcons.unstuck, size: 18),
                      label: Text(l10n.taskFocusUnstuck),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
