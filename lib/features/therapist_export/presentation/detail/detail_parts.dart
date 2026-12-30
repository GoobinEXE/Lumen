import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/icons/app_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/glass_surface.dart';
import '../../../../core/theme/lumen_glass_style.dart';
import '../../../../core/theme/responsive.dart';
import '../../../calendar/presentation/day_digest_sheet.dart';

/// Cor das séries. No claro usa o teal escuro: o `primary` fica em 2,8:1
/// sobre o card branco e a marca pede 3:1.
Color detailAccent(bool isDark) =>
    isDark ? AppColors.primaryLight : AppColors.success;

/// Estágios do sono, do escuro para o claro. No claro são os tokens do card
/// de Sono; no escuro eles somem no fundo, então sobem de claridade.
({Color deep, Color rem, Color light, Color unstaged}) sleepStageColors(
  bool isDark,
) => isDark
    ? (
        deep: const Color(0xFF4A6FB5),
        rem: const Color(0xFF8B8FE0),
        light: const Color(0xFFB9CDEE),
        unstaged: AppColors.textMutedDark,
      )
    : (
        deep: AppColors.sleepDeep,
        rem: AppColors.sleepRem,
        light: AppColors.sleepLight,
        unstaged: AppColors.textMuted,
      );

String detailDayLabel(AppLocalizations l10n, DateTime day) =>
    DateFormat.MMMEd(l10n.localeName).format(day);

String detailTimeLabel(AppLocalizations l10n, DateTime time) =>
    DateFormat.Hm(l10n.localeName).format(time);

/// Card com título e, se houver, uma linha de apoio.
class DetailCard extends StatelessWidget {
  const DetailCard({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DetailHeading(title),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class DetailHeading extends StatelessWidget {
  const DetailHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Números do topo: rótulo e valor, sem gráfico.
class DetailStats extends StatelessWidget {
  const DetailStats({super.key, required this.stats, this.note});

  final List<(String label, String value)> stats;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 28,
              runSpacing: 16,
              children: [
                for (final (label, value) in stats)
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(
                          value,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (note != null) ...[
              const SizedBox(height: 12),
              Text(note!, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class DetailMessage extends StatelessWidget {
  const DetailMessage({super.key, required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}

/// Marca da legenda e da grade. Preenchido, meio e contorno se distinguem
/// sem depender da cor.
enum DetailMark { solid, half, outline, dashedLine }

class DetailSwatch extends StatelessWidget {
  const DetailSwatch({
    super.key,
    required this.color,
    this.mark = DetailMark.solid,
    this.size,
  });

  final Color color;
  final DetailMark mark;

  /// Lado do quadrado; `null` ocupa o espaço do pai.
  final double? size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: size == null ? Size.infinite : Size.square(size!),
      painter: _SwatchPainter(color: color, mark: mark),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter({required this.color, required this.mark});

  final Color color;
  final DetailMark mark;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (mark == DetailMark.dashedLine) {
      final y = size.height / 2;
      for (var x = 0.0; x < size.width; x += 5) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 3, size.width), y),
          stroke,
        );
      }
      return;
    }
    final radius = Radius.circular(math.min(3, size.shortestSide / 3));
    final box = RRect.fromRectAndRadius(Offset.zero & size, radius);
    if (mark == DetailMark.solid) {
      canvas.drawRRect(box, fill);
      return;
    }
    if (mark == DetailMark.half) {
      canvas
        ..save()
        ..clipRRect(box)
        ..drawRect(
          Rect.fromLTWH(0, size.height / 2, size.width, size.height / 2),
          fill,
        )
        ..restore();
    }
    canvas.drawRRect(box.deflate(0.75), stroke);
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.color != color || old.mark != mark;
}

class DetailLegend extends StatelessWidget {
  const DetailLegend({super.key, required this.items, this.note});

  final List<(Color color, DetailMark mark, String label)> items;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          for (final (color, mark, label) in items)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: DetailSwatch(color: color, mark: mark, size: 12),
                ),
                const SizedBox(width: 6),
                Flexible(child: Text(label, style: style)),
              ],
            ),
          if (note != null) Text(note!, style: style),
        ],
      ),
    );
  }
}

/// Eixo de dias comum a todos os gráficos do detalhe: a coluna do dia é a
/// mesma em cada um, o toque escolhe o dia e a linha de baixo mostra o valor
/// e abre o resumo daquele dia.
class DayChartFrame extends StatefulWidget {
  const DayChartFrame({
    super.key,
    required this.l10n,
    required this.semanticTitle,
    required this.days,
    required this.leftAxisWidth,
    required this.builder,
    required this.describe,
  });

  final AppLocalizations l10n;
  final String semanticTitle;
  final List<DateTime> days;

  /// Espaço à esquerda reservado para os rótulos do eixo.
  final double leftAxisWidth;

  /// Desenha só a área do gráfico, com a mesma folga à esquerda.
  final Widget Function(BuildContext context, int? selected) builder;

  /// Valor do dia escolhido, em texto.
  final String Function(DateTime day) describe;

  @override
  State<DayChartFrame> createState() => _DayChartFrameState();
}

class _DayChartFrameState extends State<DayChartFrame> {
  DateTime? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = widget.l10n;
    final days = widget.days;
    final index = _selected == null ? -1 : days.indexOf(_selected!);
    final selected = index < 0 ? null : index;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label: l10n.clinicalDetailChartSemantics(widget.semanticTitle),
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final plot = constraints.maxWidth - widget.leftAxisWidth;
              final slot = plot / days.length;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final x = details.localPosition.dx - widget.leftAxisWidth;
                  final i = (x / slot).floor().clamp(0, days.length - 1);
                  setState(() => _selected = days[i]);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RepaintBoundary(child: widget.builder(context, selected)),
                    const SizedBox(height: 6),
                    Padding(
                      padding: EdgeInsets.only(left: widget.leftAxisWidth),
                      child: _DayLabels(l10n: l10n, days: days, slot: slot),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        if (selected == null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTapTarget),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.clinicalDetailTapChart,
                style: theme.textTheme.bodySmall,
              ),
            ),
          )
        else
          Semantics(
            liveRegion: true,
            child: DayLink(
              l10n: l10n,
              day: days[selected],
              title: detailDayLabel(l10n, days[selected]),
              lines: [widget.describe(days[selected])],
            ),
          ),
      ],
    );
  }
}

/// Dias do eixo, pulando os que não cabem. O último sempre aparece.
class _DayLabels extends StatelessWidget {
  const _DayLabels({
    required this.l10n,
    required this.days,
    required this.slot,
  });

  final AppLocalizations l10n;
  final List<DateTime> days;
  final double slot;

  @override
  Widget build(BuildContext context) {
    final style = _axisStyle(context);
    final fontSize = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final labelWidth = fontSize * 3.6;
    // O rótulo da ponta recua para caber no cartão; o vizinho abre espaço.
    final inset = math.max(0.0, (labelWidth - slot) / 2);
    final step = inset == 0 ? 1 : ((labelWidth + inset) / slot).ceil();
    final maxLeft = math.max(0.0, slot * days.length - labelWidth);
    final format = DateFormat.Md(l10n.localeName);
    return SizedBox(
      height: fontSize * 1.5,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = days.length - 1; i >= 0; i -= step)
            Positioned(
              left: math.min(slot * (i + 0.5) - labelWidth / 2, maxLeft),
              width: labelWidth,
              child: Text(
                format.format(days[i]),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

TextStyle _axisStyle(BuildContext context) => TextStyle(
  fontSize: 11,
  color: AppColors.mutedText(Theme.of(context).brightness == Brightness.dark),
  fontFeatures: const [FontFeature.tabularFigures()],
);

TextStyle detailAxisStyle(BuildContext context) => _axisStyle(context);

/// Largura do eixo numérico, com a letra do aparelho.
double detailAxisWidth(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(11) * 2.6;

/// Linha tocável que abre o resumo do dia.
class DayLink extends StatelessWidget {
  const DayLink({
    super.key,
    required this.l10n,
    required this.day,
    required this.title,
    this.lines = const [],
  });

  final AppLocalizations l10n;
  final DateTime day;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return DayTap(
      l10n: l10n,
      day: day,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final line in lines) ...[
                  const SizedBox(height: 2),
                  Text(line, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          Icon(AppIcons.chevron, color: AppColors.mutedText(isDark)),
        ],
      ),
    );
  }
}

class DayTap extends StatelessWidget {
  const DayTap({
    super.key,
    required this.l10n,
    required this.day,
    required this.child,
  });

  final AppLocalizations l10n;
  final DateTime day;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        onTapHint: l10n.clinicalDetailOpenDayHint,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => showDayDigestSheet(context, day),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinTapTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lista do período montada sob demanda, com a cara do [GlassSurface].
class DetailListSliver extends StatelessWidget {
  const DetailListSliver({
    super.key,
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.header,
  });

  final String title;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final material = lumenUsesMaterialChrome();
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 12),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: material
              ? theme.colorScheme.surfaceContainerLow
              : (isDark ? AppColors.cardDark : AppColors.cardLight),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: material
              ? null
              : Border.all(color: AppColors.glassBorder(isDark), width: 0.75),
        ),
        sliver: SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.card),
          sliver: SliverList.builder(
            itemCount: itemCount + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DetailHeading(title),
                    const SizedBox(height: 4),
                    ?header,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (i > 1) const Divider(height: 1),
                  itemBuilder(context, i - 1),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Tabela com uma linha por dia. Com letra grande ou tela estreita as
/// colunas não cabem: cada linha vira o dia e "rótulo valor" embaixo.
class DayTableSliver extends StatelessWidget {
  const DayTableSliver({
    super.key,
    required this.l10n,
    required this.title,
    required this.columns,
    required this.rows,
  });

  final AppLocalizations l10n;
  final String title;

  /// Sem a coluna do dia.
  final List<String> columns;
  final List<({DateTime day, List<String> cells})> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width =
        MediaQuery.sizeOf(context).width -
        2 * (AppSpacing.screenH + AppSpacing.card);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    // Cada coluna ocupa o que o maior texto dela pede; letra japonesa vale
    // duas.
    int measure(String text) =>
        text.runes.fold(1, (sum, rune) => sum + (rune > 0x2E80 ? 2 : 1));
    final weights = [
      math.max(measure(l10n.clinicalDetailColDay), 6),
      for (final (c, name) in columns.indexed)
        rows.fold(
          measure(name),
          (most, row) => math.max(most, measure(row.cells[c])),
        ),
    ];
    final asTable = width / weights.fold(0, (a, b) => a + b) >= 6.6 * scale;
    final dayFormat = DateFormat.Md(l10n.localeName);

    Widget cells(String first, List<String> rest, TextStyle? style) => Row(
      children: [
        for (final (i, text) in [first, ...rest].indexed)
          Expanded(
            flex: weights[i],
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 4),
              child: Text(
                text,
                textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                style: style,
              ),
            ),
          ),
      ],
    );

    final numbers = theme.textTheme.bodySmall?.copyWith(
      fontSize: 12,
      color: theme.colorScheme.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return DetailListSliver(
      title: title,
      header: asTable
          ? ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: cells(
                  l10n.clinicalDetailColDay,
                  columns,
                  theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ),
            )
          : null,
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        final labelled = [
          for (final (c, value) in row.cells.indexed) '${columns[c]} $value',
        ].join(' · ');
        if (!asTable) {
          return DayLink(
            l10n: l10n,
            day: row.day,
            title: detailDayLabel(l10n, row.day),
            lines: [labelled],
          );
        }
        return DayTap(
          l10n: l10n,
          day: row.day,
          child: Semantics(
            label: '${detailDayLabel(l10n, row.day)}. $labelled',
            excludeSemantics: true,
            child: cells(dayFormat.format(row.day), row.cells, numbers),
          ),
        );
      },
    );
  }
}

/// Barra horizontal de contagem: rótulo, "4 de 12" e o traço.
class CountBarRow extends StatelessWidget {
  const CountBarRow({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
  });

  final String label;
  final String value;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                Text(value, style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 8,
                  color: detailAccent(isDark),
                  backgroundColor: isDark
                      ? AppColors.surfaceContainerHighestDark
                      : AppColors.surfaceContainerHighLight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
