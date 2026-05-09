package com.kcgkyg.fortune_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * 총운 점수만 큰 숫자로 보여주는 작은 위젯 (2x2 권장).
 * 데이터는 Flutter 측 WidgetService.updateFortune()에서 SharedPreferences로 들어옴.
 */
class WidgetTotal : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val total = prefs.getInt("total", -1)
        val display = if (total < 0) "--" else total.toString()

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
        )

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.widget_total)
            views.setTextViewText(R.id.score_total, display)
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
