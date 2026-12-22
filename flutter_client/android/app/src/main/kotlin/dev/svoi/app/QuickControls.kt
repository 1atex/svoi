package dev.svoi.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.VpnService
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import java.io.File

object QuickControls {
    const val SERVERS = "dev.svoi.SHOW_SERVERS"
    const val CONNECT = "dev.svoi.START_SELECTED"
    private const val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

    fun open(context: Context, servers: Boolean = false): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (servers) intent.action = SERVERS
        return PendingIntent.getActivity(context, if (servers) 2 else 0, intent, flags)
    }

    fun action(context: Context, running: Boolean): PendingIntent {
        val service = Intent(context, SvoiVpnService::class.java)
        if (running) return PendingIntent.getService(context, 1, service.setAction("stop"), flags)
        if (VpnService.prepare(context) != null || !File(context.filesDir, "session.json").exists()) return open(context)
        return PendingIntent.getForegroundService(context, 3, service.setAction(CONNECT), flags)
    }

    fun refresh(context: Context) {
        runCatching { VpnWidget.render(context) }
        VpnTile.refresh()
    }
}

class VpnWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context)

    companion object {
        fun render(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(ComponentName(context, VpnWidget::class.java))
            if (ids.isEmpty()) return
            val status = VpnRuntime.status()
            val state = status.optString("state")
            val running = state == "running"
            val label = when (state) {
                "starting" -> "Подключаемся…"
                "stopping" -> "Отключаемся…"
                "running" -> status.optString("serverName").ifBlank { "SVOI · VPN включён" }
                else -> if (status.optString("error").isBlank()) "SVOI · Выключен" else "Ошибка подключения"
            }
            val views = RemoteViews(context.packageName, R.layout.vpn_widget)
            views.setTextViewText(R.id.widget_title, label)
            views.setTextViewText(R.id.widget_detail, if (running) "Подключён · Сменить ›" else "Выбрать сервер ›")
            views.setInt(R.id.widget_power, "setColorFilter", Color.parseColor(if (running) "#8EE4C2" else "#E7B96A"))
            views.setContentDescription(R.id.widget_power, if (running) "Отключить VPN" else "Подключить VPN")
            views.setOnClickPendingIntent(R.id.widget_power, QuickControls.action(context, running))
            views.setOnClickPendingIntent(R.id.widget_servers, QuickControls.open(context, true))
            manager.updateAppWidget(ids, views)
        }
    }
}

class VpnTile : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        visible = this
        render()
    }

    override fun onStopListening() {
        if (visible === this) visible = null
        super.onStopListening()
    }

    private fun render() {
        val tile = qsTile ?: return
        val status = VpnRuntime.status()
        tile.label = "SVOI VPN"
        tile.state = when (status.optString("state")) {
            "running" -> Tile.STATE_ACTIVE
            "starting", "stopping" -> Tile.STATE_UNAVAILABLE
            else -> Tile.STATE_INACTIVE
        }
        if (Build.VERSION.SDK_INT >= 29) tile.subtitle = when (tile.state) {
            Tile.STATE_ACTIVE -> status.optString("serverName").ifBlank { "Подключён" }
            Tile.STATE_INACTIVE -> "Выключен"
            else -> "Переключение…"
        }
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        if (isLocked) unlockAndRun { toggle() } else toggle()
    }

    @Suppress("DEPRECATION")
    private fun toggle() {
        val state = VpnRuntime.status().optString("state")
        if (state !in listOf("stopped", "running")) return
        val action = QuickControls.action(this, state == "running")
        try {
            if (Build.VERSION.SDK_INT >= 34 && action.isActivity) startActivityAndCollapse(action)
            else if (Build.VERSION.SDK_INT < 34 && VpnService.prepare(this) != null && state != "running") startActivityAndCollapse(Intent(this, MainActivity::class.java))
            else action.send()
        } catch (_: Exception) {
            if (Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(QuickControls.open(this))
            else startActivityAndCollapse(Intent(this, MainActivity::class.java))
        }
    }

    companion object {
        private var visible: VpnTile? = null
        fun refresh() { android.os.Handler(android.os.Looper.getMainLooper()).post { visible?.render() } }
    }
}
