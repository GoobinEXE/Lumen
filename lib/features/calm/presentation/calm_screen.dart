import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../data/calm_repository.dart';
import '../domain/calm_session.dart';
import '../domain/calm_technique.dart';
import 'calm_copy.dart';
import 'calm_help_sheet.dart';
import 'calm_options_sheet.dart';
import 'calm_providers.dart';
import 'widgets/calm_breathing.dart';
import 'widgets/calm_circle.dart';
import 'widgets/calm_grounding.dart';
import 'widgets/calm_muscles.dart';
import 'widgets/calm_stage.dart';

/// Acalmar agora em tela cheia, por cima das abas.
void openCalmScreen(BuildContext context) =>
    pushCalmScreen(Navigator.of(context, rootNavigator: true));

/// Para quem fecha uma gaveta antes de abrir: o navegador já está na mão.
void pushCalmScreen(NavigatorState root) {
  root.push(MaterialPageRoute<void>(builder: (_) => const CalmScreen()));
}

enum _Stage { ready, running, end }

/// Uma coisa por vez: o círculo que começa no toque, a técnica e o fim.
/// "Preciso de ajuda" fica embaixo o tempo todo.
class CalmScreen extends ConsumerStatefulWidget {
  const CalmScreen({super.key});

  @override
  ConsumerState<CalmScreen> createState() => _CalmScreenState();
}

class _CalmScreenState extends ConsumerState<CalmScreen> {
  _Stage _stage = _Stage.ready;
  late CalmTechnique _technique = ref.read(calmSettingsProvider).first;

  /// Muda a cada início: repetir a mesma técnica recomeça a contagem.
  int _run = 0;
  bool _completed = false;
  CalmAnswer? _answer;

  /// Fixada agora: o aviso fica no lugar do botão.
  bool _pinned = false;
  Future<String?> _sessionId = Future.value();

  /// Segue vivo se a tela fechar com uma gravação em curso; o `ref` não.
  late final _container = ProviderScope.containerOf(context, listen: false);

  void _start(CalmTechnique technique) {
    HapticFeedback.selectionClick();
    setState(() {
      _technique = technique;
      _stage = _Stage.running;
      _run++;
      _completed = false;
      _answer = null;
      _pinned = false;
    });
    _sessionId = ref.read(calmSettingsProvider).record
        ? _save(
            (repo) => repo.start(
              _container.read(calmClockProvider)(),
              day: _container.read(lumenTodayProvider),
              technique: technique,
            ),
          )
        : Future.value();
  }

  /// O registro nunca atrapalha a técnica: se a gravação falhar, a tela segue.
  Future<T?> _save<T>(Future<T> Function(CalmRepository repo) action) async {
    try {
      final result = await action(_container.read(calmRepositoryProvider));
      _container.invalidate(calmSessionsProvider);
      return result;
    } catch (_) {
      return null;
    }
  }

  void _finish({required bool completed}) {
    setState(() {
      _stage = _Stage.end;
      _completed = completed;
    });
    if (!completed) return;
    unawaited(_update((repo, id) => repo.markCompleted(id)));
  }

  void _pickAnswer(CalmAnswer answer) {
    setState(() => _answer = answer);
    unawaited(_update((repo, id) => repo.setAnswer(id, answer)));
  }

  Future<void> _update(
    Future<void> Function(CalmRepository repo, String id) change,
  ) async {
    final id = await _sessionId;
    if (id != null) await _save((repo) => change(repo, id));
  }

  Future<void> _openOptions() async {
    final picked = await CalmOptionsSheet.show(context);
    if (!mounted) return;
    if (picked != null) {
      _start(picked);
    } else if (_stage == _Stage.ready) {
      setState(() => _technique = ref.read(calmSettingsProvider).first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassScaffold(
      appBar: GlassAppBar(
        title: _stage == _Stage.running ? null : Text(l10n.calmTitle),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey((_stage, _run)),
                  child: switch (_stage) {
                    _Stage.ready => _ready(l10n, isDark),
                    _Stage.running => _running(),
                    _Stage.end => _end(l10n, isDark),
                  },
                ),
              ),
            ),
            CalmTextButton(
              label: l10n.calmHelp,
              icon: Icons.phone_outlined,
              color: AppColors.mutedText(isDark),
              onPressed: () => CalmHelpSheet.show(context),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _ready(AppLocalizations l10n, bool isDark) {
    final theme = Theme.of(context);
    final ink = isDark ? AppColors.textLight : AppColors.sleepDeep;
    return CalmStage(
      actions: [
        CalmTextButton(
          label: l10n.calmOptions,
          color: calmInk(isDark),
          onPressed: _openOptions,
        ),
      ],
      children: [
        Semantics(
          button: true,
          excludeSemantics: true,
          label: '${l10n.calmStart}: ${_technique.label(l10n)}',
          hint: _technique.description(l10n),
          onTap: () => _start(_technique),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _start(_technique),
              child: CalmCircle(
                size: CalmStage.circleSize(context),
                level: const AlwaysStoppedAnimation(0.8),
                child: Padding(
                  padding: const EdgeInsets.all(36),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      l10n.calmStart,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        ExcludeSemantics(
          child: Text(
            _technique.description(l10n),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.calmFactPasses,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.mutedText(isDark),
          ),
        ),
      ],
    );
  }

  Widget _running() {
    final settings = ref.read(calmSettingsProvider);
    void done() => _finish(completed: true);
    void stop() => _finish(completed: false);
    return switch (_technique) {
      CalmTechnique.grounding => CalmGrounding(onDone: done, onStop: stop),
      CalmTechnique.muscles => CalmMuscles(
        haptics: settings.haptics,
        onDone: done,
        onStop: stop,
      ),
      _ => CalmBreathing(
        technique: _technique,
        minutes: settings.minutes,
        haptics: settings.haptics,
        onDone: done,
        onStop: stop,
      ),
    };
  }

  Widget _end(AppLocalizations l10n, bool isDark) {
    final theme = Theme.of(context);
    final settings = ref.watch(calmSettingsProvider);
    final answer = _answer;
    final other = _technique.alternative;
    final tryOther = l10n.calmTryOther(other.label(l10n));
    return CalmStage(
      actions: [
        if (answer == CalmAnswer.worse) ...[
          ElevatedButton(
            onPressed: () => CalmHelpSheet.show(context),
            child: Text(l10n.calmHelp),
          ),
          const SizedBox(height: 8),
        ],
        if (answer == CalmAnswer.worse || answer == CalmAnswer.same) ...[
          OutlinedButton(
            onPressed: () => _start(other),
            child: Text(tryOther, textAlign: TextAlign.center),
          ),
        ],
        CalmTextButton(
          label: l10n.calmRepeat,
          color: calmInk(isDark),
          onPressed: () => _start(_technique),
        ),
        CalmTextButton(
          label: l10n.calmClose,
          color: calmInk(isDark),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            _completed ? l10n.calmEndDone : l10n.calmEndStopped,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            l10n.calmAsk,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final option in CalmAnswer.values)
              GlassChoiceChip(
                label: option.label(l10n),
                selected: option == answer,
                selectedColor: calmColor,
                checkColor: calmInk(isDark),
                onTap: () => _pickAnswer(option),
              ),
          ],
        ),
        if (answer != null) ...[
          const SizedBox(height: 16),
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              answer.reply(l10n),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (_pinned)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.calmPinned,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedText(isDark),
              ),
            ),
          )
        else if (settings.first != _technique)
          CalmTextButton(
            label: l10n.calmPin,
            icon: Icons.push_pin_outlined,
            color: calmInk(isDark),
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _pinned = true);
              ref
                  .read(calmSettingsProvider.notifier)
                  .change(settings.copyWith(first: _technique));
            },
          ),
      ],
    );
  }
}
