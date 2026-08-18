package com.kirpictures.muhur

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Ana ekran widget'ı — kasadaki EN YAKIN biten garantiyi (+ varsa en yakın
 * bakım hatırlatıcısını) gösterir. Ücretsiz katmanda da çalışır, Pro'ya
 * kilitlenmedi (bkz. DURUM.md karar notu: günlük görünürlük/alışkanlık
 * aracı, kilitlenirse büyüme motoru olma şansını kaybeder).
 *
 * Veri akışı: bu sınıf Firestore'a HİÇ erişmez. Flutter tarafı
 * (lib/services/home_widget_sync_service.dart) `watchProducts()` her
 * değiştiğinde [widgetData] (SharedPreferences) içine yazar ve
 * `HomeWidget.updateWidget()` ile bu [onUpdate]'i tetikler. Uygulama arka
 * planda/kapalıyken widget bayatlayabilir — v1 için bilinen ve kabul edilmiş
 * bir sınır (periyodik arka plan yenilemesi BİLEREK yok, bkz.
 * res/xml/muhur_widget_info.xml).
 *
 * Kişisel veri minimizasyonu: [widgetData] içinde YALNIZ ürün adı + kalan
 * gün (+ bakım adı/günü) vardır — tutar/fatura yolu/seri no/uid hiç
 * yazılmaz (bkz. Dart tarafı `HomeWidgetSummary.toWidgetData`). Anahtar
 * adları [HomeWidgetSummary] ile AYNI olmalı.
 */
class MuhurWidgetProvider : HomeWidgetProvider() {

  companion object {
    private const val KEY_STATE = "muhur_widget_state"
    private const val KEY_PRODUCT_NAME = "muhur_widget_product_name"
    private const val KEY_REMAINING_DAYS = "muhur_widget_remaining_days"
    private const val KEY_MAINTENANCE_NAME = "muhur_widget_maintenance_name"
    private const val KEY_MAINTENANCE_DAYS = "muhur_widget_maintenance_days"

    private const val STATE_HAS_WARRANTY = "hasWarranty"
    private const val STATE_NO_ACTIVE_WARRANTY = "noActiveWarranty"

    // Product.remainingWarrantyDays'in renk kovası eşikleriyle AYNI — bkz.
    // lib/theme/app_theme.dart `dayBucketFor`. Yeni bir eşik icat EDİLMEDİ,
    // buradaki iki sabit orada değişirse burada da değişmeli.
    private const val THRESHOLD_RED_MAX_DAYS = 30
    private const val THRESHOLD_AMBER_MAX_DAYS = 90
  }

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    appWidgetIds.forEach { widgetId ->
      val views = buildViews(context, widgetData)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }

  private fun buildViews(context: Context, widgetData: SharedPreferences): RemoteViews {
    return RemoteViews(context.packageName, R.layout.muhur_widget).apply {
      setOnClickPendingIntent(
          R.id.muhur_widget_root,
          HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
      )

      when (widgetData.getString(KEY_STATE, null)) {
        STATE_HAS_WARRANTY -> showWarranty(context, widgetData)
        STATE_NO_ACTIVE_WARRANTY ->
            showEmpty(context, context.getString(R.string.muhur_widget_no_active_warranty))
        else -> showEmpty(context, context.getString(R.string.muhur_widget_empty_vault))
      }
    }
  }

  private fun RemoteViews.showWarranty(context: Context, widgetData: SharedPreferences) {
    setViewVisibility(R.id.muhur_widget_content, View.VISIBLE)
    setViewVisibility(R.id.muhur_widget_empty, View.GONE)

    val productName = widgetData.getString(KEY_PRODUCT_NAME, "") ?: ""
    setTextViewText(R.id.muhur_widget_product_name, productName)

    val remainingDays = widgetData.getString(KEY_REMAINING_DAYS, "-1")?.toIntOrNull() ?: -1
    setTextViewText(
        R.id.muhur_widget_days_badge,
        context.getString(R.string.muhur_widget_days_left, remainingDays),
    )
    val (badgeBg, badgeTextColor) = badgeAppearanceFor(context, remainingDays)
    setInt(R.id.muhur_widget_days_badge, "setBackgroundResource", badgeBg)
    setInt(R.id.muhur_widget_days_badge, "setTextColor", badgeTextColor)

    val maintenanceName = widgetData.getString(KEY_MAINTENANCE_NAME, "") ?: ""
    val maintenanceDays = widgetData.getString(KEY_MAINTENANCE_DAYS, "-1")?.toIntOrNull() ?: -1
    if (maintenanceName.isNotEmpty() && maintenanceDays >= 0) {
      setViewVisibility(R.id.muhur_widget_maintenance, View.VISIBLE)
      setTextViewText(
          R.id.muhur_widget_maintenance,
          context.getString(
              R.string.muhur_widget_maintenance_upcoming,
              maintenanceName,
              maintenanceDays,
          ),
      )
    } else {
      setViewVisibility(R.id.muhur_widget_maintenance, View.GONE)
    }
  }

  private fun RemoteViews.showEmpty(context: Context, message: String) {
    setViewVisibility(R.id.muhur_widget_content, View.GONE)
    setViewVisibility(R.id.muhur_widget_empty, View.VISIBLE)
    setTextViewText(R.id.muhur_widget_empty, message)
  }

  private fun badgeAppearanceFor(context: Context, remainingDays: Int): Pair<Int, Int> {
    val (bgRes, colorRes) =
        when {
          remainingDays <= THRESHOLD_RED_MAX_DAYS ->
              R.drawable.muhur_widget_badge_red to R.color.muhur_widget_chip_red_text
          remainingDays <= THRESHOLD_AMBER_MAX_DAYS ->
              R.drawable.muhur_widget_badge_amber to R.color.muhur_widget_chip_amber_text
          else -> R.drawable.muhur_widget_badge_green to R.color.muhur_widget_chip_green_text
        }
    return bgRes to ContextCompat.getColor(context, colorRes)
  }
}
