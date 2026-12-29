package dev.prism.lumen

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews

/// Widget "Cadê minhas coisas?" da tela de início. Cada item marca por
/// broadcast, sem abrir o app; o resto do widget abre o Lumen no Dia.
class ExitWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_TOGGLE -> {
                val item = intent.data?.lastPathSegment ?: return
                ExitWidgetStore.toggle(context, item)
                updateAll(context)
                ExitWidgetBridge.notifyDart()
            }
            // Virada do dia, relógio ou fuso novo, app atualizado.
            ACTION_REFRESH,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            -> updateAll(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        updateAll(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) {
        // No Android 12+ a tela de início já tem o desenho de cada tamanho.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            manager.updateAppWidget(
                id,
                ExitWidgetRenderer(context, ExitWidgetStore.model(context)).legacy(options),
            )
        }
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(refreshIntent(context))
    }

    companion object {
        private const val ACTION_TOGGLE = "dev.prism.lumen.EXIT_WIDGET_TOGGLE"
        private const val ACTION_REFRESH = "dev.prism.lumen.EXIT_WIDGET_REFRESH"

        fun component(context: Context) = ComponentName(context, ExitWidgetProvider::class.java)

        /// Redesenha todos os widgets na tela e marca a próxima virada do dia.
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(component(context))
            if (ids.isEmpty()) return
            val model = ExitWidgetStore.model(context)
            val renderer = ExitWidgetRenderer(context, model)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                manager.updateAppWidget(ids, renderer.responsive())
            } else {
                for (id in ids) {
                    manager.updateAppWidget(id, renderer.legacy(manager.getAppWidgetOptions(id)))
                }
            }
            // Alarme inexato que não acorda o aparelho: com a tela apagada
            // ninguém vê o widget, e o aviso chega quando ela acende.
            context.getSystemService(AlarmManager::class.java)
                ?.set(AlarmManager.RTC, model.resetAt, refreshIntent(context))
        }

        fun toggleIntent(context: Context, item: String): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, ExitWidgetProvider::class.java)
                    .setAction(ACTION_TOGGLE)
                    // O endereço separa o PendingIntent de cada item.
                    .setData(Uri.parse("lumen-widget://exit/$item")),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        private fun refreshIntent(context: Context): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, ExitWidgetProvider::class.java).setAction(ACTION_REFRESH),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
    }
}

/// Desenha o widget para um tamanho em dp. Três formatos: estreito (nome
/// embaixo do ícone), largo (grade) e alto (lista). A quantidade de linhas e
/// colunas acompanha o espaço.
class ExitWidgetRenderer(
    private val context: Context,
    private val model: ExitWidgetModel,
) {
    /// Android 12+: um desenho por faixa de tamanho; a tela de início troca
    /// na hora enquanto a pessoa arrasta as bordas.
    fun responsive(): RemoteViews {
        val sizes = buildMap {
            for (width in WIDTHS) {
                for (height in HEIGHTS) {
                    put(SizeF(width.toFloat(), height.toFloat()), draw(width, height))
                }
            }
        }
        return RemoteViews(sizes)
    }

    /// Antes do Android 12: o tamanho atual, pela orientação da tela.
    fun legacy(options: Bundle): RemoteViews {
        val landscape = context.resources.configuration.orientation ==
            Configuration.ORIENTATION_LANDSCAPE
        val width = options.getInt(
            if (landscape) {
                AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
            } else {
                AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
            },
        )
        val height = options.getInt(
            if (landscape) {
                AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
            } else {
                AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            },
        )
        // Tela de início que não informa o tamanho: o padrão do cadastro.
        return draw(if (width > 0) width else 250, if (height > 0) height else 130)
    }

    fun draw(width: Int, height: Int): RemoteViews {
        val plan = ExitWidgetPlan.of(width, height, model.items.size)
        val root = RemoteViews(context.packageName, plan.format.layout)
        val count = "${model.checkedCount}/${model.items.size}"
        if (plan.showsHeader) {
            root.setTextViewText(R.id.exit_widget_count, count)
            if (plan.format != ExitWidgetFormat.SMALL) {
                // Com tudo marcado, o título vira a resposta.
                root.setTextViewText(
                    R.id.exit_widget_title,
                    if (model.allChecked) model.countText else model.title,
                )
            }
            root.setContentDescription(
                R.id.exit_widget_header,
                "${model.title} ${model.countText}",
            )
        } else {
            root.setViewVisibility(R.id.exit_widget_header, android.view.View.GONE)
        }
        root.removeAllViews(R.id.exit_widget_grid)
        for (line in model.items.take(plan.capacity).chunked(plan.columns)) {
            val row = RemoteViews(context.packageName, R.layout.exit_widget_line)
            for (item in line) row.addView(R.id.exit_widget_line, tile(item, plan.tile))
            root.addView(R.id.exit_widget_grid, row)
        }
        root.setOnClickPendingIntent(android.R.id.background, openDayIntent())
        return root
    }

    private fun tile(item: ExitWidgetItem, style: ExitWidgetTile): RemoteViews {
        val view = RemoteViews(
            context.packageName,
            if (item.checked) style.checkedLayout else style.layout,
        )
        // Na lista, o ícone do item fica e o círculo do fim mostra a marca.
        val showsCheck = item.checked && style != ExitWidgetTile.ROW
        view.setImageViewResource(
            R.id.exit_widget_icon,
            if (showsCheck) R.drawable.exit_widget_check else icon(item.id),
        )
        view.setTextViewText(R.id.exit_widget_label, item.label)
        view.setContentDescription(
            R.id.exit_widget_tile,
            "${item.label}, ${if (item.checked) model.checkedLabel else model.uncheckedLabel}",
        )
        view.setOnClickPendingIntent(
            R.id.exit_widget_tile,
            ExitWidgetProvider.toggleIntent(context, item.id),
        )
        return view
    }

    private fun openDayIntent(): PendingIntent = PendingIntent.getActivity(
        context,
        0,
        Intent(context, MainActivity::class.java)
            .setAction(ExitWidgetBridge.ACTION_OPEN_DAY)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            ),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun icon(id: String): Int = when (id) {
        "keys" -> R.drawable.exit_widget_keys
        "wallet" -> R.drawable.exit_widget_wallet
        "phone" -> R.drawable.exit_widget_phone
        "headphones" -> R.drawable.exit_widget_headphones
        "medication" -> R.drawable.exit_widget_medication
        "glasses" -> R.drawable.exit_widget_glasses
        else -> R.drawable.exit_widget_circle
    }

    private companion object {
        // 15 combinações: o RemoteViews aceita até 16.
        val WIDTHS = listOf(110, 200, 290)
        val HEIGHTS = listOf(50, 100, 150, 220, 344)
    }
}

enum class ExitWidgetFormat(val layout: Int) {
    SMALL(R.layout.exit_widget_small),
    MEDIUM(R.layout.exit_widget_medium),
    LARGE(R.layout.exit_widget_large),
}

enum class ExitWidgetTile(val layout: Int, val checkedLayout: Int) {
    STACKED(R.layout.exit_widget_tile_stacked, R.layout.exit_widget_tile_stacked_on),
    INLINE(R.layout.exit_widget_tile_inline, R.layout.exit_widget_tile_inline_on),
    ROW(R.layout.exit_widget_tile_row, R.layout.exit_widget_tile_row_on),
}

/// Quantas linhas e colunas cabem num tamanho, com alvo de toque de 44 dp.
data class ExitWidgetPlan(
    val format: ExitWidgetFormat,
    val tile: ExitWidgetTile,
    val columns: Int,
    val rows: Int,
    val showsHeader: Boolean,
) {
    val capacity: Int get() = columns * rows

    companion object {
        private const val PADDING = 16
        private const val HEADER = 28
        // 44 dp de toque mais a margem do item.
        private const val CELL = 50

        fun of(width: Int, height: Int, count: Int): ExitWidgetPlan {
            val total = maxOf(count, 1)
            val wide = width >= 200
            val showsHeader = height >= 96
            val space = height - PADDING - if (showsHeader) HEADER else 0
            val maxRows = maxOf(1, space / CELL)
            val maxColumns = maxOf(1, (width - PADDING) / CELL)

            if (wide && height >= 200) {
                // Lista; sem altura para todos, duas colunas.
                val columns = if (total <= maxRows) 1 else 2
                return ExitWidgetPlan(
                    ExitWidgetFormat.LARGE,
                    if (columns == 1) ExitWidgetTile.ROW else ExitWidgetTile.INLINE,
                    columns,
                    minOf(maxRows, rowsFor(total, columns)),
                    showsHeader,
                )
            }
            val preferred = when {
                !wide -> 2
                total == 4 && maxRows >= 2 -> 2
                else -> 3
            }
            // Uma linha só: usa a largura para caber mais itens.
            val columns = when {
                rowsFor(total, preferred) <= maxRows -> minOf(preferred, total)
                else -> minOf(maxColumns, maxOf(preferred, rowsFor(total, maxRows)))
            }
            val rows = minOf(maxRows, rowsFor(total, columns))
            return ExitWidgetPlan(
                if (wide) ExitWidgetFormat.MEDIUM else ExitWidgetFormat.SMALL,
                if (wide && rows > 1) ExitWidgetTile.INLINE else ExitWidgetTile.STACKED,
                columns,
                rows,
                showsHeader,
            )
        }

        private fun rowsFor(count: Int, columns: Int): Int = (count + columns - 1) / columns
    }
}
