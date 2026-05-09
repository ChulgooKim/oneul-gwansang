package com.kcgkyg.fortune_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * 총운 점수 + 한 줄 헤드라인 + 서브라인. 가로형 위젯 (4x2 권장).
 */
class WidgetHeadline : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val total = prefs.getInt("total", -1)
        val totalDisplay = if (total < 0) "--" else total.toString()
        val headline = prefs.getString("headline", null) ?: "오늘의 운세를 확인해주세요"
        val subline = prefs.getString("subline", null) ?: "앱을 열어 운세를 받아보세요"

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
        )

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.widget_headline)
            views.setTextViewText(R.id.score_total, totalDisplay)
            views.setTextViewText(R.id.headline, headline)
            views.setTextViewText(R.id.subline, subline)
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
