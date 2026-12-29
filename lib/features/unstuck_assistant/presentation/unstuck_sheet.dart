import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/glass_chip.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../calm/presentation/calm_copy.dart';
import '../../calm/presentation/calm_screen.dart';
import '../../tasks/domain/task_item.dart';
import '../../tasks/presentation/task_providers.dart';
import '../domain/unstuck_context.dart';
import 'unstuck_copy.dart';
import 'unstuck_providers.dart';
import 'widgets/unstuck_minute.dart';
import 'widgets/unstuck_swap.dart';

/// Des-Trava: três passos curtos para a situação de agora. A gaveta abre com
/// os passos prontos; escolher a situação é opcional.
class UnstuckSheet extends ConsumerStatefulWidget {
  const UnstuckSheet({super.key, this.taskTitle, this.firstPart});

  /// Tarefa em foco, citada nos passos 2 e 3.
  final String? taskTitle;

  /// Primeiro micro-passo ainda por fazer da tarefa.
  final String? firstPart;

  static Future<void> show(
    BuildContext context, {
    String? taskTitle,
    String? firstPart,
  }) {
    return showLumenSheet<void>(
      context: context,
      builder: (ctx) =>
          UnstuckSheet(taskTitle: taskTitle, firstPart: firstPart),
    );
  }

  @override
  ConsumerState<UnstuckSheet> createState() => _UnstuckSheetState();
}

class _UnstuckSheetState extends ConsumerState<UnstuckSheet>
    with SingleTickerProviderStateMixin {
  static const _stepCount = 3;

  /// Abertura guardada para a linha do dia e a contagem da semana (F3).
  late final Future<String?> _sessionId;
  late final ProviderContainer _container;
  late final AnimationController _orbController;
  final _cardKey = GlobalKey();
  final _minuteKey = GlobalKey();

  late UnstuckContext _context;

  /// Situação já gravada na sessão.
  UnstuckContext? _recordedContext;
  bool _fromCheckIn = false;

  /// A pessoa abriu a escolha depois de ela ter sido recolhida.
  bool _reopenedPicker = false;
  int _currentStep = 0;

  Timer? _timer;

  /// Hora em que o minuto termina. A contagem sai dela, e não de um contador,
  /// para não atrasar quando o app fica em segundo plano.
  DateTime? _endsAt;
  int _secondsLeft = UnstuckMinute.totalSeconds;
  UnstuckMinutePhase _phase = UnstuckMinutePhase.idle;
  bool _completionSaved = false;

  bool _askingRepeat = false;
  bool _savingRepeat = false;
  String? _repeatNotice;

  bool get _isLastStep => _currentStep == _stepCount - 1;

  /// Tela baixa ou texto grande: o cabeçalho e a escolha encolhem para o
  /// primeiro passo aparecer sem rolar.
  bool get _compact {
    final media = MediaQuery.of(context);
    return media.size.height / media.textScaler.scale(1) < 600;
  }

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    // O container segue vivo depois que a gaveta fecha; o `ref` não.
    _container = ProviderScope.containerOf(context, listen: false);
    final now = _now();
    final today = _container.read(lumenTodayProvider);
    final suggested = suggestUnstuckContext(
      latestCheckInForUnstuck(
        _container.read(moodEntriesProvider).valueOrNull ?? const [],
        now,
        today: today,
      ),
      now,
      today: today,
    );
    _context = suggested ?? UnstuckContext.starting;
    _fromCheckIn = suggested != null;
    _recordedContext = suggested;
    _sessionId = _container
        .read(unstuckRepositoryProvider)
        .start(now, day: today, context: suggested)
        .then<String?>((session) {
          _container.invalidate(unstuckSessionsProvider);
          return session.id;
        })
        .catchError((Object _) => null);
  }

  DateTime _now() => _container.read(unstuckClockProvider)();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _orbController.stop();
    } else if (!_orbController.isAnimating) {
      _orbController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _orbController.dispose();
    super.dispose();
  }

  /// A situação entra na sessão quando o check-in sugeriu, quando a pessoa
  /// escolheu ou quando ela fez o primeiro passo. Abrir e fechar não conta
  /// como "Não consigo começar".
  Future<void> _recordContext() async {
    if (_recordedContext == _context) return;
    final context = _recordedContext = _context;
    final id = await _sessionId;
    if (id == null) return;
    await _container.read(unstuckRepositoryProvider).setContext(id, context);
    _container.invalidate(unstuckSessionsProvider);
  }

  /// Conta uma vez por abertura, no fim do minuto: fechar sem tocar em
  /// Concluir também vale.
  Future<void> _recordCompletion() async {
    if (_completionSaved) return;
    _completionSaved = true;
    final id = await _sessionId;
    if (id == null) return;
    await _container.read(unstuckRepositoryProvider).markCompleted(id);
    _container.invalidate(unstuckSessionsProvider);
  }

  void _pickContext(UnstuckContext picked) {
    setState(() {
      _reopenedPicker = false;
      if (picked == _context) return;
      _context = picked;
      _fromCheckIn = false;
      _currentStep = 0;
      _resetMinute();
    });
    unawaited(_recordContext());
  }

  void _resetMinute() {
    _timer?.cancel();
    _timer = null;
    _endsAt = null;
    _secondsLeft = UnstuckMinute.totalSeconds;
    _phase = UnstuckMinutePhase.idle;
    _askingRepeat = false;
    _repeatNotice = null;
  }

  void _startTimer() {
    HapticFeedback.lightImpact();
    setState(() {
      _resetMinute();
      _endsAt = _now().add(const Duration(seconds: UnstuckMinute.totalSeconds));
      _phase = UnstuckMinutePhase.running;
    });
    // Quatro leituras por segundo: o número troca na hora certa mesmo quando
    // o sistema atrasa um tique, e a volta ao app aparece de imediato.
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void _tick() {
    final endsAt = _endsAt;
    if (endsAt == null) return;
    final left = (endsAt.difference(_now()).inMilliseconds / 1000).ceil().clamp(
      0,
      UnstuckMinute.totalSeconds,
    );
    if (left == _secondsLeft) return;
    if (left > 0) {
      setState(() => _secondsLeft = left);
      return;
    }
    _timer?.cancel();
    _timer = null;
    HapticFeedback.mediumImpact();
    setState(() {
      _secondsLeft = 0;
      _phase = UnstuckMinutePhase.done;
    });
    unawaited(_recordCompletion());
    _reveal();
  }

  void _advance(AppLocalizations l10n) {
    if (_isLastStep) {
      if (_phase != UnstuckMinutePhase.done) return;
      HapticFeedback.lightImpact();
      Navigator.pop(context);
      showGlassToast(context, l10n.unstuckCongratsSnack);
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _currentStep++;
      _reopenedPicker = false;
    });
    unawaited(_recordContext());
    _reveal();
  }

  /// Em tela baixa ou com texto grande, o que pede ação agora pode ficar
  /// abaixo da dobra: o card nos passos 1 e 2, o minuto no 3. Quando já está
  /// visível, não rola nada.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = (_isLastStep ? _minuteKey : _cardKey).currentContext;
      final box = target?.findRenderObject();
      if (target == null || box is! RenderBox) return;
      final viewport = Scrollable.maybeOf(target)?.position.viewportDimension;
      // Mais alto que a tela: vale o começo, não o fim.
      final fits = viewport == null || box.size.height <= viewport;
      Scrollable.ensureVisible(
        target,
        alignmentPolicy: fits
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.explicit,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _repeatDaily(String step, AppLocalizations l10n) async {
    if (_savingRepeat) return;
    setState(() => _savingRepeat = true);
    HapticFeedback.selectionClick();
    // Criar o notifier antes de ler garante a lista já semeada; o repositório
    // tem a lista gravada mesmo com a tela de tarefas ainda carregando.
    final notifier = _container.read(tasksListProvider.notifier);
    try {
      final tasks = await _container.read(taskRepositoryProvider).getTasks();
      // Tarefa pontual ou semanal com o mesmo nome não repete todo dia.
      final exists = tasks.any(
        (t) =>
            t.active &&
            t.recurrence == TaskRecurrence.daily &&
            sameUnstuckTask(t.title, step),
      );
      if (!exists) {
        await notifier.upsert(TaskItem(id: const Uuid().v4(), title: step));
      }
      if (!mounted) return;
      setState(() {
        _askingRepeat = false;
        _repeatNotice = exists
            ? l10n.unstuckRepeatExists
            : l10n.unstuckRepeatSaved;
      });
    } finally {
      if (mounted) setState(() => _savingRepeat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final steps = unstuckStepsFor(
      l10n,
      _context,
      ref.watch(unstuckOwnStepsProvider)[_context],
    );
    final step = steps[_currentStep];

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      footer: _GradientCta(
        label: _isLastStep ? l10n.finishUnstuckButton : step.action,
        onPressed: _isLastStep && _phase != UnstuckMinutePhase.done
            ? null
            : () => _advance(l10n),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(l10n),
          const SizedBox(height: 18),
          UnstuckSwap(child: _picker(l10n)),
          const SizedBox(height: 18),
          _StepProgress(current: _currentStep, count: _stepCount),
          const SizedBox(height: 18),
          KeyedSubtree(
            key: _cardKey,
            child: UnstuckSwap(
              slide: true,
              onSettled: _reveal,
              child: _StepCard(
                key: ValueKey((_context, _currentStep)),
                step: step,
                notes: _taskNotes(l10n),
              ),
            ),
          ),
          if (_context == UnstuckContext.overload) _calmLink(l10n),
          const SizedBox(height: 22),
          // O minuto do passo 3 aparece esmaecido desde o início: a gaveta
          // guarda o lugar dele e o card não anda quando ele chega.
          KeyedSubtree(
            key: _minuteKey,
            child: UnstuckSwap(
              onSettled: _reveal,
              child: _askingRepeat
                  ? UnstuckRepeatQuestion(
                      key: const ValueKey('repeat'),
                      options: [
                        for (final step in steps.take(_stepCount - 1))
                          unstuckStepAsTask(step.instruction),
                      ],
                      onPick: _savingRepeat
                          ? null
                          : (step) => _repeatDaily(step, l10n),
                      onSkip: () {
                        setState(() => _askingRepeat = false);
                        _reveal();
                      },
                    )
                  : UnstuckMinute(
                      key: const ValueKey('minute'),
                      active: _isLastStep,
                      phase: _phase,
                      secondsLeft: _secondsLeft,
                      startLabel: steps.last.action,
                      onStart: _startTimer,
                      repeatNotice: _repeatNotice,
                      onRepeat: () {
                        HapticFeedback.selectionClick();
                        setState(() => _askingRepeat = true);
                        _reveal();
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tarefa em foco nos passos 2 e 3: o minuto diz "fique só nisso", e a
  /// pessoa não precisa lembrar em quê. Em sobrecarga ela fica de fora, porque
  /// o minuto é de pausa.
  List<String> _taskNotes(AppLocalizations l10n) {
    final task = widget.taskTitle?.trim() ?? '';
    if (_currentStep == 0 ||
        task.isEmpty ||
        _context == UnstuckContext.overload) {
      return const [];
    }
    final part = widget.firstPart?.trim() ?? '';
    return [
      l10n.unstuckStepForTask(task),
      if (part.isNotEmpty) l10n.unstuckStepFirstPart(part),
    ];
  }

  /// Estímulo demais pode ser agitação forte: a saída para o Acalmar agora
  /// fecha esta gaveta antes de abrir.
  Widget _calmLink(AppLocalizations l10n) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: calmInk(isDark),
          minimumSize: const Size(0, kMinTapTarget),
        ),
        onPressed: () {
          final root = Navigator.of(context, rootNavigator: true);
          Navigator.pop(context);
          pushCalmScreen(root);
        },
        icon: const Icon(AppIcons.calm, size: 18),
        label: Text(l10n.calmFromOverload),
      ),
    );
  }

  Widget _header(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        _AssistantOrb(controller: _orbController),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_compact)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.unstuck.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    l10n.unstuckModeBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: unstuckInk(isDark),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Text(
                l10n.unstuckSheetTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              if (!_compact) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.unstuckSheetSubtitle,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
        IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.close_rounded, color: AppColors.mutedText(isDark)),
        ),
      ],
    );
  }

  /// Os quatro chips no passo 1. Depois dele, ou quando o check-in já disse a
  /// situação, só ela aparece e abre a escolha no toque.
  Widget _picker(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final open =
        _reopenedPicker || (_currentStep == 0 && !_compact && !_fromCheckIn);
    final fromCheckIn = _fromCheckIn && (open || _currentStep == 0);

    return Column(
      key: ValueKey(open),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A largura toda mantém a troca alinhada à esquerda.
        const SizedBox(width: double.infinity),
        if (open) ...[
          Text(
            l10n.unstuckContextQuestion,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final option in UnstuckContext.values)
                GlassChoiceChip(
                  label: option.label(l10n),
                  selected: option == _context,
                  selectedColor: AppColors.unstuck,
                  checkColor: unstuckInk(isDark),
                  onTap: () => _pickContext(option),
                ),
            ],
          ),
        ] else
          Semantics(
            container: true,
            button: true,
            excludeSemantics: true,
            label: _context.label(l10n),
            hint: l10n.unstuckContextQuestion,
            onTap: () => setState(() => _reopenedPicker = true),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _reopenedPicker = true),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinTapTarget),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: GlassChip(
                    label: _context.label(l10n),
                    avatar: Icon(
                      Icons.expand_more_rounded,
                      size: 18,
                      color: AppColors.mutedText(isDark),
                    ),
                    onTap: () => setState(() => _reopenedPicker = true),
                  ),
                ),
              ),
            ),
          ),
        if (fromCheckIn) ...[
          const SizedBox(height: 8),
          Text(
            l10n.unstuckContextFromCheckIn,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.mutedText(isDark),
            ),
          ),
        ],
      ],
    );
  }
}

/// Três barras: quanto já foi e quanto falta.
class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.current, required this.count});

  final int current;
  final int count;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 6,
              margin: EdgeInsets.only(right: i < count - 1 ? 8 : 0),
              decoration: BoxDecoration(
                color: i <= current
                    ? AppColors.unstuck
                    : (isDark
                          ? AppColors.surfaceContainerHighestDark
                          : AppColors.surfaceContainerHighestLight),
                borderRadius: BorderRadius.circular(AppRadii.pill),
                boxShadow: i <= current
                    ? [
                        BoxShadow(
                          color: AppColors.unstuck.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({super.key, required this.step, required this.notes});

  final UnstuckStepCopy step;

  /// Tarefa em foco e por onde começar, quando há.
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Semantics(
      container: true,
      // Depois de "Feito" o foco fica no botão: o passo novo é anunciado.
      liveRegion: true,
      excludeSemantics: true,
      label: ['${step.title}. ${step.instruction}', ...notes].join('\n'),
      child: SizedBox(
        width: double.infinity,
        child: GlassSurface(
          borderRadius: AppRadii.card,
          padding: const EdgeInsets.all(18),
          tint: AppColors.unstuck,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                step.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: unstuckInk(isDark),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                step.instruction,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
              for (var i = 0; i < notes.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 12 : 4),
                  child: Text(
                    notes[i],
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.textTheme.bodyLarge?.color,
                      fontWeight: i == 0 ? FontWeight.w600 : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantOrb extends StatelessWidget {
  const _AssistantOrb({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return _orb(scale: 1, glow: 0.35);
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(controller.value);
        return _orb(scale: 0.96 + (0.08 * t), glow: 0.25 + (0.2 * t));
      },
    );
  }

  Widget _orb({required double scale, required double glow}) {
    return Transform.scale(
      scale: scale,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.unstuck,
          boxShadow: [
            BoxShadow(
              color: AppColors.unstuck.withValues(alpha: glow),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _GradientCta extends StatelessWidget {
  const _GradientCta({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      label: label,
      onTap: onPressed,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: SizedBox(
          width: double.infinity,
          height: 56,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.button),
              color: AppColors.unstuck,
              // No escuro a sombra borrada sobre o vidro vira um retângulo
              // cinza atrás do botão; o coral já se destaca sozinho.
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.unstuck.withValues(
                          alpha: enabled ? 0.28 : 0.1,
                        ),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.button),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                overlayColor: glassInkOverlay,
                child: Center(
                  child: Text(
                    label,
                    // Texto escuro: branco sobre o coral fica abaixo de 3:1.
                    style: const TextStyle(
                      color: AppColors.textDark,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
