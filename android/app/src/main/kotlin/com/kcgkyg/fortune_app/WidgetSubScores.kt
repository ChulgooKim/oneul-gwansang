package com.kcgkyg.fortune_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * 4종 점수(재물·연애·건강·총운)를 2x2 그리드로 보여주는 중형 위젯.
 */
class WidgetSubScores : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        fun pick(key: String): String {
            val value = prefs.getInt(key, -1)
            return if (value < 0) "--" else value.toString()
        }

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
        )

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.widget_sub_scores)
            views.setTextViewText(R.id.score_wealth, pick("wealth"))
            views.setTextViewText(R.id.score_love, pick("love"))
            views.setTextViewText(R.id.score_health, pick("health"))
            views.setTextViewText(R.id.score_total, pick("total"))
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
