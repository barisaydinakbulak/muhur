import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// Uygulama adı
  ///
  /// In tr, this message translates to:
  /// **'Mühür'**
  String get appName;

  /// No description provided for @cancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get delete;

  /// No description provided for @openLabel.
  ///
  /// In tr, this message translates to:
  /// **'Aç'**
  String get openLabel;

  /// No description provided for @shareLabel.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get shareLabel;

  /// No description provided for @notNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil'**
  String get notNow;

  /// No description provided for @allowPermission.
  ///
  /// In tr, this message translates to:
  /// **'İzin ver'**
  String get allowPermission;

  /// No description provided for @copyTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Kopyala'**
  String get copyTooltip;

  /// No description provided for @loadingEllipsis.
  ///
  /// In tr, this message translates to:
  /// **'Yükleniyor…'**
  String get loadingEllipsis;

  /// No description provided for @currentlyUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi kullanılamıyor'**
  String get currentlyUnavailable;

  /// No description provided for @comingSoonBadge.
  ///
  /// In tr, this message translates to:
  /// **'Çok yakında'**
  String get comingSoonBadge;

  /// No description provided for @navVault.
  ///
  /// In tr, this message translates to:
  /// **'Kasa'**
  String get navVault;

  /// No description provided for @navProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get navProfile;

  /// No description provided for @bootstrapAuthError.
  ///
  /// In tr, this message translates to:
  /// **'Oturum açılamadı. Lütfen internet bağlantınızı kontrol edip uygulamayı yeniden başlatın.'**
  String get bootstrapAuthError;

  /// No description provided for @welcomeTagline.
  ///
  /// In tr, this message translates to:
  /// **'Faturalarınız ve garantileriniz tek bir kasada — süresi dolmadan haber verelim.'**
  String get welcomeTagline;

  /// No description provided for @continueWithGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google ile devam et'**
  String get continueWithGoogle;

  /// No description provided for @skipForNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdilik atla'**
  String get skipForNow;

  /// No description provided for @googleSignInFailed.
  ///
  /// In tr, this message translates to:
  /// **'Google ile giriş yapılamadı: {error}'**
  String googleSignInFailed(String error);

  /// No description provided for @vaultAwaitsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasan seni bekliyor'**
  String get vaultAwaitsTitle;

  /// No description provided for @vaultAwaitsBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu Google hesabına bağlı bir kasa zaten var. Ona geçersen şu anki misafir kasandaki {count} ürün bu hesaba taşınmaz.'**
  String vaultAwaitsBody(int count);

  /// No description provided for @orDivider.
  ///
  /// In tr, this message translates to:
  /// **'veya'**
  String get orDivider;

  /// No description provided for @continueWithApple.
  ///
  /// In tr, this message translates to:
  /// **'Apple ile devam et'**
  String get continueWithApple;

  /// No description provided for @appleSignInFailed.
  ///
  /// In tr, this message translates to:
  /// **'Apple ile giriş yapılamadı: {error}'**
  String appleSignInFailed(String error);

  /// No description provided for @appleVaultAwaitsBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu Apple hesabına bağlı bir kasa zaten var. Ona geçersen şu anki misafir kasandaki {count} ürün bu hesaba taşınmaz.'**
  String appleVaultAwaitsBody(int count);

  /// No description provided for @switchToMyVault.
  ///
  /// In tr, this message translates to:
  /// **'Kasama geç'**
  String get switchToMyVault;

  /// No description provided for @vaultSwitchFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kasana geçilemedi: {error}'**
  String vaultSwitchFailed(String error);

  /// No description provided for @continueFailed.
  ///
  /// In tr, this message translates to:
  /// **'Devam edilemedi: {error}'**
  String continueFailed(String error);

  /// No description provided for @guestBannerText.
  ///
  /// In tr, this message translates to:
  /// **'Misafir moddasın — kasan yalnız bu cihazda'**
  String get guestBannerText;

  /// No description provided for @guestBannerDismiss.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get guestBannerDismiss;

  /// No description provided for @guestBannerSignInAction.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yap'**
  String get guestBannerSignInAction;

  /// No description provided for @shareUnsupportedFile.
  ///
  /// In tr, this message translates to:
  /// **'Bu dosya türünü okuyamıyorum. PDF ya da görsel paylaşabilirsiniz.'**
  String get shareUnsupportedFile;

  /// No description provided for @addedToVault.
  ///
  /// In tr, this message translates to:
  /// **'Kasaya eklendi'**
  String get addedToVault;

  /// No description provided for @sessionNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Oturum bulunamadı. Lütfen tekrar deneyin.'**
  String get sessionNotFound;

  /// No description provided for @fileSelectFailed.
  ///
  /// In tr, this message translates to:
  /// **'Dosya seçilemedi: {error}'**
  String fileSelectFailed(String error);

  /// No description provided for @receiptScanFailed.
  ///
  /// In tr, this message translates to:
  /// **'Fatura okunamadı: {error}'**
  String receiptScanFailed(String error);

  /// No description provided for @batchScanProgressTitle.
  ///
  /// In tr, this message translates to:
  /// **'{done}/{total} işleniyor'**
  String batchScanProgressTitle(int done, int total);

  /// No description provided for @batchScanCancelButton.
  ///
  /// In tr, this message translates to:
  /// **'İptal'**
  String get batchScanCancelButton;

  /// No description provided for @batchScanCancellingLabel.
  ///
  /// In tr, this message translates to:
  /// **'İptal ediliyor…'**
  String get batchScanCancellingLabel;

  /// No description provided for @batchStatusQueued.
  ///
  /// In tr, this message translates to:
  /// **'Sırada'**
  String get batchStatusQueued;

  /// No description provided for @batchStatusProcessing.
  ///
  /// In tr, this message translates to:
  /// **'İşleniyor…'**
  String get batchStatusProcessing;

  /// No description provided for @batchStatusSuccess.
  ///
  /// In tr, this message translates to:
  /// **'Okundu'**
  String get batchStatusSuccess;

  /// No description provided for @batchStatusSuccessWithStore.
  ///
  /// In tr, this message translates to:
  /// **'{store} faturası okundu'**
  String batchStatusSuccessWithStore(String store);

  /// No description provided for @batchStatusError.
  ///
  /// In tr, this message translates to:
  /// **'Okunamadı'**
  String get batchStatusError;

  /// No description provided for @batchStatusLimitSkipped.
  ///
  /// In tr, this message translates to:
  /// **'Limit doldu, işlenmedi'**
  String get batchStatusLimitSkipped;

  /// No description provided for @batchStatusCancelled.
  ///
  /// In tr, this message translates to:
  /// **'İptal edildi'**
  String get batchStatusCancelled;

  /// No description provided for @batchSkipButton.
  ///
  /// In tr, this message translates to:
  /// **'Atla'**
  String get batchSkipButton;

  /// No description provided for @batchLimitInfoMessage.
  ///
  /// In tr, this message translates to:
  /// **'{processed} belge işlendi, {skipped} tanesi için limit doldu'**
  String batchLimitInfoMessage(int processed, int skipped);

  /// No description provided for @batchSummarySnackbar.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} ürün kasana eklendi} other {{count} ürün kasana eklendi}}'**
  String batchSummarySnackbar(int count);

  /// No description provided for @batchSummaryWithErrorsSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} ürün kasana eklendi} other {{count} ürün kasana eklendi}}, {failed, plural, one {{failed} belge okunamadı} other {{failed} belge okunamadı}}'**
  String batchSummaryWithErrorsSnackbar(int count, int failed);

  /// No description provided for @emptyVaultTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasanız henüz boş'**
  String get emptyVaultTitle;

  /// No description provided for @emptyVaultSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Aşağıdaki + butonuna dokunarak ilk ürününüzü ekleyin.'**
  String get emptyVaultSubtitle;

  /// No description provided for @inboxPendingCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} e-posta faturası onay bekliyor} other {{count} e-posta faturası onay bekliyor}}'**
  String inboxPendingCount(int count);

  /// No description provided for @failedInboxCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} e-posta okunamadı} other {{count} e-posta okunamadı}}'**
  String failedInboxCount(int count);

  /// No description provided for @failedInboxDialogTitle.
  ///
  /// In tr, this message translates to:
  /// **'Okunamayan e-postalar'**
  String get failedInboxDialogTitle;

  /// No description provided for @inboxFailedReasonNoAttachment.
  ///
  /// In tr, this message translates to:
  /// **'Ekinde fatura yoktu'**
  String get inboxFailedReasonNoAttachment;

  /// No description provided for @inboxFailedReasonParseFailed.
  ///
  /// In tr, this message translates to:
  /// **'Belge okunamadı'**
  String get inboxFailedReasonParseFailed;

  /// No description provided for @clearAction.
  ///
  /// In tr, this message translates to:
  /// **'Temizle'**
  String get clearAction;

  /// No description provided for @closeAction.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get closeAction;

  /// No description provided for @failedInboxCleared.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtlar temizlendi'**
  String get failedInboxCleared;

  /// No description provided for @warrantyEndingSoon.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} ürünün garantisi {days} gün içinde bitiyor} other {{count} ürünün garantisi {days} gün içinde bitiyor}}'**
  String warrantyEndingSoon(int count, int days);

  /// No description provided for @planLimitBanner.
  ///
  /// In tr, this message translates to:
  /// **'Kasanda {count}/{limit} ürün — sınırsız için Pro'**
  String planLimitBanner(int count, int limit);

  /// No description provided for @upcomingWarrantiesLabel.
  ///
  /// In tr, this message translates to:
  /// **'YAKLAŞAN GARANTİLER'**
  String get upcomingWarrantiesLabel;

  /// No description provided for @allProductsLabel.
  ///
  /// In tr, this message translates to:
  /// **'TÜM ÜRÜNLER · {count}'**
  String allProductsLabel(int count);

  /// No description provided for @allProductsLabelBase.
  ///
  /// In tr, this message translates to:
  /// **'TÜM ÜRÜNLER'**
  String get allProductsLabelBase;

  /// No description provided for @vaultSearchTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Ara'**
  String get vaultSearchTooltip;

  /// No description provided for @vaultSearchPlaceholder.
  ///
  /// In tr, this message translates to:
  /// **'Ürün, mağaza veya marka ara'**
  String get vaultSearchPlaceholder;

  /// No description provided for @vaultFilterAllChip.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get vaultFilterAllChip;

  /// No description provided for @vaultCategoryLabel.
  ///
  /// In tr, this message translates to:
  /// **'KATEGORİ'**
  String get vaultCategoryLabel;

  /// No description provided for @vaultWarrantyStatusLabel.
  ///
  /// In tr, this message translates to:
  /// **'GARANTİ DURUMU'**
  String get vaultWarrantyStatusLabel;

  /// No description provided for @vaultWarrantyStatusUpcoming.
  ///
  /// In tr, this message translates to:
  /// **'Yaklaşan'**
  String get vaultWarrantyStatusUpcoming;

  /// No description provided for @vaultWarrantyStatusExpired.
  ///
  /// In tr, this message translates to:
  /// **'Süresi dolmuş'**
  String get vaultWarrantyStatusExpired;

  /// No description provided for @vaultWarrantyStatusActive.
  ///
  /// In tr, this message translates to:
  /// **'Aktif'**
  String get vaultWarrantyStatusActive;

  /// No description provided for @vaultSearchEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç bulunamadı'**
  String get vaultSearchEmptyTitle;

  /// No description provided for @vaultSearchEmptySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Farklı bir arama terimi deneyin veya filtreleri temizleyin.'**
  String get vaultSearchEmptySubtitle;

  /// No description provided for @daysRemainingChip.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} gün} other {{count} gün}}'**
  String daysRemainingChip(int count);

  /// No description provided for @warrantyRingDaySuffix.
  ///
  /// In tr, this message translates to:
  /// **'g'**
  String get warrantyRingDaySuffix;

  /// No description provided for @warrantyRingDaysLeftCaption.
  ///
  /// In tr, this message translates to:
  /// **'GÜN KALDI'**
  String get warrantyRingDaysLeftCaption;

  /// No description provided for @heroProductCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} ürün} other {{count} ürün}}'**
  String heroProductCount(int count);

  /// No description provided for @heroValueCaption.
  ///
  /// In tr, this message translates to:
  /// **'Kasandaki değer'**
  String get heroValueCaption;

  /// No description provided for @heroSummaryLine.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} ürün} other {{count} ürün}} · en yakın bitiş {days} gün'**
  String heroSummaryLine(int count, int days);

  /// No description provided for @heroTotalValueLabel.
  ///
  /// In tr, this message translates to:
  /// **'Toplam değer {amount}'**
  String heroTotalValueLabel(String amount);

  /// No description provided for @heroFreeQuotaChip.
  ///
  /// In tr, this message translates to:
  /// **'{count}/{limit} ürün'**
  String heroFreeQuotaChip(int count, int limit);

  /// No description provided for @heroFreeQuotaTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Ücretsiz planda {limit} ürüne kadar ekleyebilirsin — sınırsız için Pro'**
  String heroFreeQuotaTooltip(int limit);

  /// No description provided for @vaultAllSafeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tüm garantilerin güvende'**
  String get vaultAllSafeTitle;

  /// No description provided for @vaultAllSafeSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'En yakın bitiş: {date}'**
  String vaultAllSafeSubtitle(String date);

  /// No description provided for @detailsSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'DETAYLAR'**
  String get detailsSectionLabel;

  /// No description provided for @googleConnected.
  ///
  /// In tr, this message translates to:
  /// **'Google hesabınıza bağlandı'**
  String get googleConnected;

  /// No description provided for @appleConnected.
  ///
  /// In tr, this message translates to:
  /// **'Apple hesabınıza bağlandı'**
  String get appleConnected;

  /// No description provided for @connectFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bağlanılamadı: {error}'**
  String connectFailed(String error);

  /// No description provided for @accountInUseTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu Google hesabı zaten kullanımda'**
  String get accountInUseTitle;

  /// No description provided for @accountInUseBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu Google hesabı başka bir kasaya bağlı. Mevcut Google hesabındaki kasana geçersen, bu cihazdaki {count} ürünlük anonim kasaya bir daha erişemezsin.'**
  String accountInUseBody(int count);

  /// No description provided for @appleAccountInUseTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu Apple hesabı zaten kullanımda'**
  String get appleAccountInUseTitle;

  /// No description provided for @appleAccountInUseBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu Apple hesabı başka bir kasaya bağlı. Mevcut Apple hesabındaki kasana geçersen, bu cihazdaki {count} ürünlük anonim kasaya bir daha erişemezsin.'**
  String appleAccountInUseBody(int count);

  /// No description provided for @switchToExistingAccount.
  ///
  /// In tr, this message translates to:
  /// **'Mevcut hesabımdaki kasaya geç'**
  String get switchToExistingAccount;

  /// No description provided for @switchFailed.
  ///
  /// In tr, this message translates to:
  /// **'Geçiş yapılamadı: {error}'**
  String switchFailed(String error);

  /// No description provided for @signOutFailed.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yapılamadı: {error}'**
  String signOutFailed(String error);

  /// No description provided for @signedOutConfirmation.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yapıldı'**
  String get signedOutConfirmation;

  /// No description provided for @signOut.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get signOut;

  /// No description provided for @guestUserTitle.
  ///
  /// In tr, this message translates to:
  /// **'Misafir kullanıcı'**
  String get guestUserTitle;

  /// No description provided for @unknownUser.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı'**
  String get unknownUser;

  /// No description provided for @guestVaultSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasan yalnızca bu cihazda saklanıyor'**
  String get guestVaultSubtitle;

  /// No description provided for @muhurProTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mühür Pro'**
  String get muhurProTitle;

  /// No description provided for @emailIngestTitle.
  ///
  /// In tr, this message translates to:
  /// **'E-posta ile ekle'**
  String get emailIngestTitle;

  /// No description provided for @connectGoogleForEmailSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kalıcı e-posta adresin için önce Google ile bağlan'**
  String get connectGoogleForEmailSubtitle;

  /// No description provided for @emailAddressPermanentNote.
  ///
  /// In tr, this message translates to:
  /// **'Bu adres hesabına bağlıdır — değişmez'**
  String get emailAddressPermanentNote;

  /// No description provided for @copiedSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Kopyalandı'**
  String get copiedSnackbar;

  /// No description provided for @backupVaultTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasanı yedekle'**
  String get backupVaultTitle;

  /// No description provided for @backupVaultBody.
  ///
  /// In tr, this message translates to:
  /// **'Google hesabınla bağlanırsan kasan telefon değişse bile korunur.'**
  String get backupVaultBody;

  /// No description provided for @connectWithGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google ile bağlan'**
  String get connectWithGoogle;

  /// No description provided for @connectWithApple.
  ///
  /// In tr, this message translates to:
  /// **'Apple ile bağlan'**
  String get connectWithApple;

  /// No description provided for @deleteAccountMenuTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı sil'**
  String get deleteAccountMenuTitle;

  /// No description provided for @deleteAccountWarningTitleLinked.
  ///
  /// In tr, this message translates to:
  /// **'Hesabını sil'**
  String get deleteAccountWarningTitleLinked;

  /// No description provided for @deleteAccountWarningTitleGuest.
  ///
  /// In tr, this message translates to:
  /// **'Kasanı sil'**
  String get deleteAccountWarningTitleGuest;

  /// No description provided for @deleteAccountWarningBodyLinked.
  ///
  /// In tr, this message translates to:
  /// **'{count} ürün, bunlara ait tüm belgeler ve {email} adresine bağlı kasan kalıcı olarak silinecek. Bu işlem geri alınamaz.'**
  String deleteAccountWarningBodyLinked(int count, String email);

  /// No description provided for @deleteAccountWarningBodyGuest.
  ///
  /// In tr, this message translates to:
  /// **'{count} ürün ve bunlara ait tüm belgeler dahil kasan kalıcı olarak silinecek. Bu işlem geri alınamaz.'**
  String deleteAccountWarningBodyGuest(int count);

  /// No description provided for @deleteAccountWarningContinue.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get deleteAccountWarningContinue;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Son adım'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmWord.
  ///
  /// In tr, this message translates to:
  /// **'SİL'**
  String get deleteAccountConfirmWord;

  /// No description provided for @deleteAccountConfirmInstruction.
  ///
  /// In tr, this message translates to:
  /// **'Onaylamak için kutuya \"{word}\" yaz'**
  String deleteAccountConfirmInstruction(String word);

  /// No description provided for @deleteAccountConfirmButton.
  ///
  /// In tr, this message translates to:
  /// **'Kalıcı olarak sil'**
  String get deleteAccountConfirmButton;

  /// No description provided for @deleteAccountDeletingLabel.
  ///
  /// In tr, this message translates to:
  /// **'Siliniyor…'**
  String get deleteAccountDeletingLabel;

  /// No description provided for @deleteAccountSuccessSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Kasan ve tüm verilerin kalıcı olarak silindi'**
  String get deleteAccountSuccessSnackbar;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In tr, this message translates to:
  /// **'Hesap silinemedi: {error}'**
  String deleteAccountFailed(String error);

  /// No description provided for @retryLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get retryLabel;

  /// No description provided for @deleteProductTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ürünü sil'**
  String get deleteProductTitle;

  /// No description provided for @deleteProductBody.
  ///
  /// In tr, this message translates to:
  /// **'\"{name}\" kasadan kalıcı olarak silinecek. Emin misiniz?'**
  String deleteProductBody(String name);

  /// No description provided for @deleteFailed.
  ///
  /// In tr, this message translates to:
  /// **'Silinemedi: {error}'**
  String deleteFailed(String error);

  /// No description provided for @notifPrefSaveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim tercihi kaydedilemedi: {error}'**
  String notifPrefSaveFailed(String error);

  /// No description provided for @documentOpenFailed.
  ///
  /// In tr, this message translates to:
  /// **'Belge açılamadı: {error}'**
  String documentOpenFailed(String error);

  /// No description provided for @documentShareFailed.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşılamadı: {error}'**
  String documentShareFailed(String error);

  /// No description provided for @labelStore.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza'**
  String get labelStore;

  /// No description provided for @labelCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get labelCategory;

  /// No description provided for @labelPurchaseDate.
  ///
  /// In tr, this message translates to:
  /// **'Satın alma tarihi'**
  String get labelPurchaseDate;

  /// No description provided for @labelAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get labelAmount;

  /// No description provided for @labelWarrantyDuration.
  ///
  /// In tr, this message translates to:
  /// **'Garanti süresi'**
  String get labelWarrantyDuration;

  /// No description provided for @monthsSuffix.
  ///
  /// In tr, this message translates to:
  /// **'{months} ay'**
  String monthsSuffix(int months);

  /// No description provided for @labelWarrantyEnd.
  ///
  /// In tr, this message translates to:
  /// **'Garanti bitiş'**
  String get labelWarrantyEnd;

  /// No description provided for @labelBrand.
  ///
  /// In tr, this message translates to:
  /// **'Marka'**
  String get labelBrand;

  /// No description provided for @labelModel.
  ///
  /// In tr, this message translates to:
  /// **'Model'**
  String get labelModel;

  /// No description provided for @labelSerialNumber.
  ///
  /// In tr, this message translates to:
  /// **'Seri No'**
  String get labelSerialNumber;

  /// No description provided for @noDocumentAttached.
  ///
  /// In tr, this message translates to:
  /// **'Bu ürüne bağlı bir belge yok'**
  String get noDocumentAttached;

  /// No description provided for @pdfDocumentLabel.
  ///
  /// In tr, this message translates to:
  /// **'PDF belge'**
  String get pdfDocumentLabel;

  /// No description provided for @warrantyNotificationsLabel.
  ///
  /// In tr, this message translates to:
  /// **'GARANTİ BİLDİRİMLERİ'**
  String get warrantyNotificationsLabel;

  /// No description provided for @notify60Label.
  ///
  /// In tr, this message translates to:
  /// **'60 gün kala'**
  String get notify60Label;

  /// No description provided for @notify30Label.
  ///
  /// In tr, this message translates to:
  /// **'30 gün kala'**
  String get notify30Label;

  /// No description provided for @notify7Label.
  ///
  /// In tr, this message translates to:
  /// **'7 gün kala'**
  String get notify7Label;

  /// No description provided for @maintenanceSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'PERİYODİK BAKIM'**
  String get maintenanceSectionLabel;

  /// No description provided for @maintenanceOffLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get maintenanceOffLabel;

  /// No description provided for @maintenanceNextDateLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki bakım: {date}'**
  String maintenanceNextDateLabel(String date);

  /// No description provided for @maintenanceMarkDoneButton.
  ///
  /// In tr, this message translates to:
  /// **'Bakımı bugün yaptırdım'**
  String get maintenanceMarkDoneButton;

  /// No description provided for @maintenancePickDateButton.
  ///
  /// In tr, this message translates to:
  /// **'Farklı tarih seç'**
  String get maintenancePickDateButton;

  /// No description provided for @maintenanceMarkDoneSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Bakım tarihi güncellendi'**
  String get maintenanceMarkDoneSnackbar;

  /// No description provided for @maintenanceSaveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bakım ayarı kaydedilemedi: {error}'**
  String maintenanceSaveFailed(String error);

  /// No description provided for @maintenanceNoReminders.
  ///
  /// In tr, this message translates to:
  /// **'Bu ürün için bakım hatırlatıcısı yok.'**
  String get maintenanceNoReminders;

  /// No description provided for @maintenanceAddReminderButton.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatıcı ekle'**
  String get maintenanceAddReminderButton;

  /// No description provided for @maintenanceDefaultReminderName.
  ///
  /// In tr, this message translates to:
  /// **'Bakım'**
  String get maintenanceDefaultReminderName;

  /// No description provided for @maintenanceReminderNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatıcı adı'**
  String get maintenanceReminderNameLabel;

  /// No description provided for @maintenanceReminderNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Muayene, Kasko, Filtre değişimi'**
  String get maintenanceReminderNameHint;

  /// No description provided for @maintenanceIntervalLabel.
  ///
  /// In tr, this message translates to:
  /// **'Aralık'**
  String get maintenanceIntervalLabel;

  /// No description provided for @maintenanceReminderDeleteTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatıcıyı sil'**
  String get maintenanceReminderDeleteTooltip;

  /// No description provided for @maintenanceReminderSaveButton.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get maintenanceReminderSaveButton;

  /// No description provided for @maintenanceReminderLimitReached.
  ///
  /// In tr, this message translates to:
  /// **'Bir ürüne en fazla {max} hatırlatıcı eklenebilir.'**
  String maintenanceReminderLimitReached(int max);

  /// No description provided for @maintenanceSuggestTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bakım hatırlatıcısı kuralım mı?'**
  String get maintenanceSuggestTitle;

  /// No description provided for @maintenanceSuggestSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Seçtiklerin ürünle birlikte kaydedilir; bakım zamanı yaklaşınca bildirim alırsın.'**
  String get maintenanceSuggestSubtitle;

  /// No description provided for @maintenanceSuggestChipLabel.
  ///
  /// In tr, this message translates to:
  /// **'{name} · {months} ay'**
  String maintenanceSuggestChipLabel(String name, int months);

  /// No description provided for @documentViewerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Belge'**
  String get documentViewerTitle;

  /// No description provided for @receiptApprovalTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fatura Onayı'**
  String get receiptApprovalTitle;

  /// No description provided for @addProductTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ürün Ekle'**
  String get addProductTitle;

  /// No description provided for @fieldProductName.
  ///
  /// In tr, this message translates to:
  /// **'Ürün adı *'**
  String get fieldProductName;

  /// No description provided for @validationProductNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Ürün adı gerekli'**
  String get validationProductNameRequired;

  /// No description provided for @hintProductName.
  ///
  /// In tr, this message translates to:
  /// **'Örn. MacBook Air M3'**
  String get hintProductName;

  /// No description provided for @fieldStore.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza *'**
  String get fieldStore;

  /// No description provided for @validationStoreRequired.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza gerekli'**
  String get validationStoreRequired;

  /// No description provided for @hintStore.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Apple'**
  String get hintStore;

  /// No description provided for @fieldDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarih *'**
  String get fieldDate;

  /// No description provided for @fieldAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar (₺) *'**
  String get fieldAmount;

  /// No description provided for @validationAmountInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir tutar girin'**
  String get validationAmountInvalid;

  /// No description provided for @categoryLabel.
  ///
  /// In tr, this message translates to:
  /// **'KATEGORİ'**
  String get categoryLabel;

  /// No description provided for @fieldWarrantyMonths.
  ///
  /// In tr, this message translates to:
  /// **'Garanti süresi (ay)'**
  String get fieldWarrantyMonths;

  /// No description provided for @warrantyTableHelperNote.
  ///
  /// In tr, this message translates to:
  /// **'{brand} standart garantisi: {months} ay'**
  String warrantyTableHelperNote(String brand, int months);

  /// No description provided for @validationMonthsInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir ay sayısı girin'**
  String get validationMonthsInvalid;

  /// No description provided for @hintWarrantyMonths.
  ///
  /// In tr, this message translates to:
  /// **'Örn. 12'**
  String get hintWarrantyMonths;

  /// No description provided for @optionalDetailsLabel.
  ///
  /// In tr, this message translates to:
  /// **'Detaylar (opsiyonel)'**
  String get optionalDetailsLabel;

  /// No description provided for @productSaveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi: {error}'**
  String productSaveFailed(String error);

  /// No description provided for @addToVaultButton.
  ///
  /// In tr, this message translates to:
  /// **'Kasaya ekle'**
  String get addToVaultButton;

  /// No description provided for @documentPreviewLabel.
  ///
  /// In tr, this message translates to:
  /// **'Belge önizlemesi'**
  String get documentPreviewLabel;

  /// No description provided for @receiptRead.
  ///
  /// In tr, this message translates to:
  /// **'Fatura okundu ✓'**
  String get receiptRead;

  /// No description provided for @receiptReadByModel.
  ///
  /// In tr, this message translates to:
  /// **'Fatura okundu — {model}'**
  String receiptReadByModel(String model);

  /// No description provided for @notAReceiptWarning.
  ///
  /// In tr, this message translates to:
  /// **'Bu bir fatura/fiş gibi görünmüyor. Alanları elle doldurup yine de devam edebilirsiniz.'**
  String get notAReceiptWarning;

  /// No description provided for @lowConfidenceFieldWarning.
  ///
  /// In tr, this message translates to:
  /// **'⚠ Bu alan net okunamadı — kontrol et'**
  String get lowConfidenceFieldWarning;

  /// No description provided for @documentMissingBanner.
  ///
  /// In tr, this message translates to:
  /// **'Belge yok — bilgiler e-postadan çıkarıldı'**
  String get documentMissingBanner;

  /// No description provided for @noWarrantyProductBanner.
  ///
  /// In tr, this message translates to:
  /// **'Bu belgede garanti takibi gereken bir ürün görünmüyor — yine de kaydetmek istersen alanları elle doldurabilirsin'**
  String get noWarrantyProductBanner;

  /// No description provided for @addDocumentButton.
  ///
  /// In tr, this message translates to:
  /// **'Belge ekle'**
  String get addDocumentButton;

  /// No description provided for @documentAttachedSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Belge eklendi'**
  String get documentAttachedSnackbar;

  /// No description provided for @documentAttachFailed.
  ///
  /// In tr, this message translates to:
  /// **'Belge eklenemedi: {error}'**
  String documentAttachFailed(String error);

  /// No description provided for @editProductTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ürün Düzenle'**
  String get editProductTitle;

  /// No description provided for @editProductTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get editProductTooltip;

  /// No description provided for @editProductSaveButton.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get editProductSaveButton;

  /// No description provided for @editProductFieldAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar *'**
  String get editProductFieldAmount;

  /// No description provided for @editProductFieldCurrency.
  ///
  /// In tr, this message translates to:
  /// **'Para birimi'**
  String get editProductFieldCurrency;

  /// No description provided for @editProductValidationWarrantyInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir garanti süresi girin (1-600 ay)'**
  String get editProductValidationWarrantyInvalid;

  /// No description provided for @editProductSavedSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Ürün güncellendi'**
  String get editProductSavedSnackbar;

  /// No description provided for @scanSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Nasıl ekleyelim?'**
  String get scanSheetTitle;

  /// No description provided for @scanSheetSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Belgeyi okutmak en hızlısı — alanları yapay zekâ doldurur'**
  String get scanSheetSubtitle;

  /// No description provided for @scanCamera.
  ///
  /// In tr, this message translates to:
  /// **'Fatura tara (kamera)'**
  String get scanCamera;

  /// No description provided for @scanCameraSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Belgeyi çek, alanlar kendiliğinden dolsun'**
  String get scanCameraSubtitle;

  /// No description provided for @scanRecommendedBadge.
  ///
  /// In tr, this message translates to:
  /// **'ÖNERİLEN'**
  String get scanRecommendedBadge;

  /// No description provided for @scanGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç'**
  String get scanGallery;

  /// No description provided for @scanGallerySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Birden fazla görsel seçebilirsin — toplu tarama'**
  String get scanGallerySubtitle;

  /// No description provided for @scanPdf.
  ///
  /// In tr, this message translates to:
  /// **'PDF seç'**
  String get scanPdf;

  /// No description provided for @scanPdfSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Birden fazla PDF seçebilirsin — toplu tarama'**
  String get scanPdfSubtitle;

  /// No description provided for @scanManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle ekle'**
  String get scanManual;

  /// No description provided for @scanManualSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Belge yok — alanları kendin doldur'**
  String get scanManualSubtitle;

  /// No description provided for @savingLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kaydediliyor…'**
  String get savingLabel;

  /// No description provided for @proComingSoonSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Çok yakında — Pro satışa açıldığında haber vereceğiz'**
  String get proComingSoonSnackbar;

  /// No description provided for @proSignInPromptSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Satın almadan önce Google ile giriş yap — Pro üyeliğin hesabına bağlansın'**
  String get proSignInPromptSnackbar;

  /// No description provided for @proSignInRequiredSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yapılmadı — satın alma başlatılmadı'**
  String get proSignInRequiredSnackbar;

  /// No description provided for @proSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasanın sınırını kaldır, her şeyini güvenceye al'**
  String get proSubtitle;

  /// No description provided for @proFeatureUnlimited.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız ürün (ücretsizde {limit})'**
  String proFeatureUnlimited(int limit);

  /// No description provided for @proFeatureUnlimitedBatchScan.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız toplu tarama (ücretsizde tek seferde 5 belge)'**
  String get proFeatureUnlimitedBatchScan;

  /// No description provided for @proFeatureNoWatermark.
  ///
  /// In tr, this message translates to:
  /// **'Filigransız Doğrulama Kartı'**
  String get proFeatureNoWatermark;

  /// No description provided for @proFeatureBackupExport.
  ///
  /// In tr, this message translates to:
  /// **'Kasayı dışa aktar (PDF/CSV)'**
  String get proFeatureBackupExport;

  /// No description provided for @proFeatureSpendingReport.
  ///
  /// In tr, this message translates to:
  /// **'Kategori/tarih bazlı harcama raporu'**
  String get proFeatureSpendingReport;

  /// No description provided for @proBadgeLabel.
  ///
  /// In tr, this message translates to:
  /// **'PRO'**
  String get proBadgeLabel;

  /// No description provided for @proGateExportTitle.
  ///
  /// In tr, this message translates to:
  /// **'Dışa aktarma Pro\'da'**
  String get proGateExportTitle;

  /// No description provided for @proGateExportSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasanın tamamını PDF ya da CSV olarak indir'**
  String get proGateExportSubtitle;

  /// No description provided for @proGateReportTitle.
  ///
  /// In tr, this message translates to:
  /// **'Harcama raporu Pro\'da'**
  String get proGateReportTitle;

  /// No description provided for @proGateReportSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kategori ve yıl bazında ne harcadığını gör'**
  String get proGateReportSubtitle;

  /// No description provided for @proUnlockedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mühür Pro etkin!'**
  String get proUnlockedTitle;

  /// No description provided for @proUnlockedSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Artık kasanda şunlar açık:'**
  String get proUnlockedSubtitle;

  /// No description provided for @proUnlockedContinueButton.
  ///
  /// In tr, this message translates to:
  /// **'Harika, devam et'**
  String get proUnlockedContinueButton;

  /// No description provided for @proActiveLabel.
  ///
  /// In tr, this message translates to:
  /// **'Pro aktif'**
  String get proActiveLabel;

  /// No description provided for @proActiveExpirySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Yenileme: {date}'**
  String proActiveExpirySubtitle(String date);

  /// No description provided for @proActiveNoExpirySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Aboneliğin aktif'**
  String get proActiveNoExpirySubtitle;

  /// No description provided for @proManageSubscriptionAction.
  ///
  /// In tr, this message translates to:
  /// **'Yönet'**
  String get proManageSubscriptionAction;

  /// No description provided for @proActivePlanMonthly.
  ///
  /// In tr, this message translates to:
  /// **'Pro aktif — Aylık plan'**
  String get proActivePlanMonthly;

  /// No description provided for @proActivePlanYearly.
  ///
  /// In tr, this message translates to:
  /// **'Pro aktif — Yıllık plan'**
  String get proActivePlanYearly;

  /// No description provided for @proYearlyTopPlanNote.
  ///
  /// In tr, this message translates to:
  /// **'Zaten en kapsamlı plandasın — yapılacak bir yükseltme yok'**
  String get proYearlyTopPlanNote;

  /// No description provided for @switchToYearlyButton.
  ///
  /// In tr, this message translates to:
  /// **'Yıllığa geç'**
  String get switchToYearlyButton;

  /// No description provided for @proSwitchProrationNote.
  ///
  /// In tr, this message translates to:
  /// **'Kalan aylık süren yıllık plana aktarılır — aynı dönem için iki kez ödemezsin'**
  String get proSwitchProrationNote;

  /// No description provided for @proSwitchToYearlySuccessSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Yıllık plana geçildi'**
  String get proSwitchToYearlySuccessSnackbar;

  /// No description provided for @planMonthly.
  ///
  /// In tr, this message translates to:
  /// **'Aylık'**
  String get planMonthly;

  /// No description provided for @planYearly.
  ///
  /// In tr, this message translates to:
  /// **'Yıllık'**
  String get planYearly;

  /// No description provided for @upgradeToProButton.
  ///
  /// In tr, this message translates to:
  /// **'Pro\'ya geç'**
  String get upgradeToProButton;

  /// No description provided for @cancelAnytimeNote.
  ///
  /// In tr, this message translates to:
  /// **'İstediğin an iptal · Google Play üzerinden'**
  String get cancelAnytimeNote;

  /// No description provided for @cancelAnytimeNoteIos.
  ///
  /// In tr, this message translates to:
  /// **'İstediğin an iptal · Apple hesabından yönet'**
  String get cancelAnytimeNoteIos;

  /// No description provided for @restorePurchasesAction.
  ///
  /// In tr, this message translates to:
  /// **'Satın alımları geri yükle'**
  String get restorePurchasesAction;

  /// No description provided for @proTermsOfUseAction.
  ///
  /// In tr, this message translates to:
  /// **'Kullanım Şartları'**
  String get proTermsOfUseAction;

  /// No description provided for @proPrivacyPolicyAction.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik Politikası'**
  String get proPrivacyPolicyAction;

  /// No description provided for @proPurchaseSuccessSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Mühür Pro etkinleştirildi'**
  String get proPurchaseSuccessSnackbar;

  /// No description provided for @proPurchaseErrorSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Satın alma tamamlanamadı, tekrar dene'**
  String get proPurchaseErrorSnackbar;

  /// No description provided for @restoreSuccessSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Satın alımların geri yüklendi'**
  String get restoreSuccessSnackbar;

  /// No description provided for @restoreNothingFoundSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Geri yüklenecek bir satın alma bulunamadı'**
  String get restoreNothingFoundSnackbar;

  /// No description provided for @notifPermissionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Garantin bitmeden haber verelim mi?'**
  String get notifPermissionTitle;

  /// No description provided for @notifPermissionBody.
  ///
  /// In tr, this message translates to:
  /// **'Garanti süresi dolmadan 60, 30 ve 7 gün kala sana bildirim gönderelim. İstediğin zaman ürün detayındaki \"Garanti bildirimleri\" kartından kapatabilirsin.'**
  String get notifPermissionBody;

  /// No description provided for @notifPermissionBlockedWarning.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni verilmedi — bu ürün için hatırlatma gönderilemez.'**
  String get notifPermissionBlockedWarning;

  /// No description provided for @notifPermissionEnableButton.
  ///
  /// In tr, this message translates to:
  /// **'İzin ver'**
  String get notifPermissionEnableButton;

  /// No description provided for @onboardingSkip.
  ///
  /// In tr, this message translates to:
  /// **'Atla'**
  String get onboardingSkip;

  /// No description provided for @onboardingStart.
  ///
  /// In tr, this message translates to:
  /// **'Başla'**
  String get onboardingStart;

  /// No description provided for @onboardingNext.
  ///
  /// In tr, this message translates to:
  /// **'İleri'**
  String get onboardingNext;

  /// No description provided for @onboardingTitle1.
  ///
  /// In tr, this message translates to:
  /// **'Fişini çek, gerisini bırak'**
  String get onboardingTitle1;

  /// No description provided for @onboardingBody1.
  ///
  /// In tr, this message translates to:
  /// **'Kamerayla ya da galeriden tara — tek fiş ya da onlarcasını birden; yapay zekâ ürün, tutar ve garanti bilgisini senin için okur.'**
  String get onboardingBody1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In tr, this message translates to:
  /// **'Garantin bitmeden haber veririz'**
  String get onboardingTitle2;

  /// No description provided for @onboardingBody2.
  ///
  /// In tr, this message translates to:
  /// **'Süre dolmadan 60, 30 ve 7 gün kala hatırlatırız — hiçbir garanti gözden kaçmaz.'**
  String get onboardingBody2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In tr, this message translates to:
  /// **'Bakımını da unutmayız'**
  String get onboardingTitle3;

  /// No description provided for @onboardingBody3.
  ///
  /// In tr, this message translates to:
  /// **'Kombiden araç muayenesine, dilediğin aralıkla bakım hatırlatıcısı kur — garanti bitse bile cihazın bakımsız kalmaz.'**
  String get onboardingBody3;

  /// No description provided for @onboardingTitle4.
  ///
  /// In tr, this message translates to:
  /// **'Sorun çıkarsa yanındayız'**
  String get onboardingTitle4;

  /// No description provided for @onboardingBody4.
  ///
  /// In tr, this message translates to:
  /// **'En yakın yetkili servisi bul, gerekirse hazır THH dilekçe taslağını bir dokunuşla oluştur.'**
  String get onboardingBody4;

  /// No description provided for @onboardingTitle5.
  ///
  /// In tr, this message translates to:
  /// **'İkinci elde güven ver'**
  String get onboardingTitle5;

  /// No description provided for @onboardingBody5.
  ///
  /// In tr, this message translates to:
  /// **'Ürününü satarken garantisinin gerçek olduğunu kanıtlayan Doğrulama Kartı\'nı paylaş.'**
  String get onboardingBody5;

  /// No description provided for @onboardingTitle6.
  ///
  /// In tr, this message translates to:
  /// **'Belgen hep yanında'**
  String get onboardingTitle6;

  /// No description provided for @onboardingBody6.
  ///
  /// In tr, this message translates to:
  /// **'Kasandaki her fatura tek dokunuşla açılır, aranır, dışa aktarılır ya da paylaşılır.'**
  String get onboardingBody6;

  /// No description provided for @feedbackMenuTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geri bildirim gönder'**
  String get feedbackMenuTitle;

  /// No description provided for @rateAppMenuTitle.
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı değerlendir'**
  String get rateAppMenuTitle;

  /// No description provided for @feedbackScreenTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geri Bildirim'**
  String get feedbackScreenTitle;

  /// No description provided for @feedbackCategoryLabel.
  ///
  /// In tr, this message translates to:
  /// **'KATEGORİ'**
  String get feedbackCategoryLabel;

  /// No description provided for @feedbackCategoryBug.
  ///
  /// In tr, this message translates to:
  /// **'Hata'**
  String get feedbackCategoryBug;

  /// No description provided for @feedbackCategorySuggestion.
  ///
  /// In tr, this message translates to:
  /// **'Öneri'**
  String get feedbackCategorySuggestion;

  /// No description provided for @feedbackCategoryOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get feedbackCategoryOther;

  /// No description provided for @feedbackMessageLabel.
  ///
  /// In tr, this message translates to:
  /// **'Mesajın'**
  String get feedbackMessageLabel;

  /// No description provided for @feedbackMessageHint.
  ///
  /// In tr, this message translates to:
  /// **'Neyin yanlış gittiğini ya da ne istediğini anlat...'**
  String get feedbackMessageHint;

  /// No description provided for @feedbackMessageRequired.
  ///
  /// In tr, this message translates to:
  /// **'Lütfen bir mesaj yaz'**
  String get feedbackMessageRequired;

  /// No description provided for @feedbackContactMeLabel.
  ///
  /// In tr, this message translates to:
  /// **'E-postamla iletişime geçilebilir'**
  String get feedbackContactMeLabel;

  /// No description provided for @feedbackEmailHint.
  ///
  /// In tr, this message translates to:
  /// **'ornek@eposta.com'**
  String get feedbackEmailHint;

  /// No description provided for @feedbackEmailRequired.
  ///
  /// In tr, this message translates to:
  /// **'E-posta adresi gerekli'**
  String get feedbackEmailRequired;

  /// No description provided for @feedbackSendButton.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get feedbackSendButton;

  /// No description provided for @feedbackSendFailed.
  ///
  /// In tr, this message translates to:
  /// **'Gönderilemedi: {error}'**
  String feedbackSendFailed(String error);

  /// No description provided for @feedbackSentSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Geri bildirimin için teşekkürler'**
  String get feedbackSentSnackbar;

  /// No description provided for @aiResultWrongLink.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç hatalı mıydı?'**
  String get aiResultWrongLink;

  /// No description provided for @aiFeedbackContextMessage.
  ///
  /// In tr, this message translates to:
  /// **'Fatura Onayı ekranında AI sonucu hatalıydı. Model: {model}\n\nDetay:\n'**
  String aiFeedbackContextMessage(String model);

  /// No description provided for @verificationCardCreateButton.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama Kartı oluştur'**
  String get verificationCardCreateButton;

  /// No description provided for @verificationCardSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama Kartı'**
  String get verificationCardSheetTitle;

  /// No description provided for @verificationCardSheetSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'İkinci el satışta paylaş — alıcıya faturaya göre bilgi ve kalan garantiyi gösterir.'**
  String get verificationCardSheetSubtitle;

  /// No description provided for @verificationCardShowAmountLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı göster'**
  String get verificationCardShowAmountLabel;

  /// No description provided for @verificationCardShowSerialLabel.
  ///
  /// In tr, this message translates to:
  /// **'Seri numarasını göster'**
  String get verificationCardShowSerialLabel;

  /// No description provided for @verificationCardGenerateFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kart oluşturulamadı: {error}'**
  String verificationCardGenerateFailed(String error);

  /// No description provided for @verificationCardBrandTag.
  ///
  /// In tr, this message translates to:
  /// **'Mühür ile kayıt altında'**
  String get verificationCardBrandTag;

  /// No description provided for @verificationCardRemainingWarrantyLabel.
  ///
  /// In tr, this message translates to:
  /// **'KALAN GARANTİ'**
  String get verificationCardRemainingWarrantyLabel;

  /// No description provided for @verificationCardWarrantyStatusLabel.
  ///
  /// In tr, this message translates to:
  /// **'GARANTİ DURUMU'**
  String get verificationCardWarrantyStatusLabel;

  /// No description provided for @verificationCardWarrantyEnded.
  ///
  /// In tr, this message translates to:
  /// **'Garanti sona erdi'**
  String get verificationCardWarrantyEnded;

  /// No description provided for @verificationCardWatermark.
  ///
  /// In tr, this message translates to:
  /// **'Mühür ile oluşturuldu'**
  String get verificationCardWatermark;

  /// No description provided for @verificationCardColophon.
  ///
  /// In tr, this message translates to:
  /// **'Bu kart, kullanıcının Mühür kasasındaki faturadan üretilmiştir. Oluşturma: {date}'**
  String verificationCardColophon(String date);

  /// No description provided for @authorizedServiceSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'YETKİLİ SERVİS'**
  String get authorizedServiceSectionLabel;

  /// No description provided for @authorizedServicePageLabel.
  ///
  /// In tr, this message translates to:
  /// **'{brand} yetkili servis sayfası'**
  String authorizedServicePageLabel(String brand);

  /// No description provided for @authorizedServiceSearchLabel.
  ///
  /// In tr, this message translates to:
  /// **'{brand} yetkili servisini ara'**
  String authorizedServiceSearchLabel(String brand);

  /// No description provided for @authorizedServiceOpenFailed.
  ///
  /// In tr, this message translates to:
  /// **'Açılamadı'**
  String get authorizedServiceOpenFailed;

  /// No description provided for @serviceDirectoryTitle.
  ///
  /// In tr, this message translates to:
  /// **'{brand} Yetkili Servis'**
  String serviceDirectoryTitle(String brand);

  /// No description provided for @serviceDirectoryOfficialSupportLabel.
  ///
  /// In tr, this message translates to:
  /// **'MARKANIN RESMİ DESTEK KANALLARI'**
  String get serviceDirectoryOfficialSupportLabel;

  /// No description provided for @serviceDirectoryNoSupportLine.
  ///
  /// In tr, this message translates to:
  /// **'Bu marka için kayıtlı destek hattı yok.'**
  String get serviceDirectoryNoSupportLine;

  /// No description provided for @serviceDirectoryCallButton.
  ///
  /// In tr, this message translates to:
  /// **'Ara'**
  String get serviceDirectoryCallButton;

  /// No description provided for @serviceDirectoryWhatsappButton.
  ///
  /// In tr, this message translates to:
  /// **'WhatsApp'**
  String get serviceDirectoryWhatsappButton;

  /// No description provided for @serviceDirectoryVerifyHereLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yetkili servisini buradan doğrula'**
  String get serviceDirectoryVerifyHereLabel;

  /// No description provided for @serviceDirectoryFinderActionLabel.
  ///
  /// In tr, this message translates to:
  /// **'{brand} yetkili servisleri — {city}'**
  String serviceDirectoryFinderActionLabel(String brand, String city);

  /// No description provided for @serviceDirectoryFinderPickCityLabel.
  ///
  /// In tr, this message translates to:
  /// **'Şehir seç'**
  String get serviceDirectoryFinderPickCityLabel;

  /// No description provided for @serviceDirectoryNearbyLabel.
  ///
  /// In tr, this message translates to:
  /// **'YAKINDAKİ SERVİSLER (ARAMA SONUCU)'**
  String get serviceDirectoryNearbyLabel;

  /// No description provided for @serviceDirectoryNearbyExpandHint.
  ///
  /// In tr, this message translates to:
  /// **'Listeyi görmek için dokunun.'**
  String get serviceDirectoryNearbyExpandHint;

  /// No description provided for @serviceDirectoryCityFieldPlaceholder.
  ///
  /// In tr, this message translates to:
  /// **'Şehir seçin'**
  String get serviceDirectoryCityFieldPlaceholder;

  /// No description provided for @serviceDirectoryCityPickerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Şehir seç'**
  String get serviceDirectoryCityPickerTitle;

  /// No description provided for @serviceDirectorySearchCityHint.
  ///
  /// In tr, this message translates to:
  /// **'Şehir ara'**
  String get serviceDirectorySearchCityHint;

  /// No description provided for @serviceDirectoryBackToCitiesTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Şehirlere dön'**
  String get serviceDirectoryBackToCitiesTooltip;

  /// No description provided for @serviceDirectoryDistrictPickerTitle.
  ///
  /// In tr, this message translates to:
  /// **'{city} - ilçe seç'**
  String serviceDirectoryDistrictPickerTitle(String city);

  /// No description provided for @serviceDirectorySearchDistrictHint.
  ///
  /// In tr, this message translates to:
  /// **'İlçe ara'**
  String get serviceDirectorySearchDistrictHint;

  /// No description provided for @serviceDirectoryWholeCityOption.
  ///
  /// In tr, this message translates to:
  /// **'Tüm {city} (ilçe belirtmeden)'**
  String serviceDirectoryWholeCityOption(String city);

  /// No description provided for @serviceDirectorySideAnadolu.
  ///
  /// In tr, this message translates to:
  /// **'Anadolu Yakası'**
  String get serviceDirectorySideAnadolu;

  /// No description provided for @serviceDirectorySideAvrupa.
  ///
  /// In tr, this message translates to:
  /// **'Avrupa Yakası'**
  String get serviceDirectorySideAvrupa;

  /// No description provided for @serviceDirectoryNoDistrictResults.
  ///
  /// In tr, this message translates to:
  /// **'Bu aramaya uyan ilçe yok.'**
  String get serviceDirectoryNoDistrictResults;

  /// No description provided for @serviceDirectoryEmptyCityPrompt.
  ///
  /// In tr, this message translates to:
  /// **'Sonuçları görmek için bir şehir seçin.'**
  String get serviceDirectoryEmptyCityPrompt;

  /// No description provided for @serviceDirectoryDisclaimerBanner.
  ///
  /// In tr, this message translates to:
  /// **'Bu sonuçlar arama motorundan derlenir; Mühür bu işletmelerin yetkili servis olduğunu doğrulamaz. Yetkisiz serviste yaptırılan tamir garantinizi düşürebilir — yetkili olduğunu markanın kendi sayfasından teyit edin.'**
  String get serviceDirectoryDisclaimerBanner;

  /// No description provided for @serviceDirectoryNoResults.
  ///
  /// In tr, this message translates to:
  /// **'Bu şehirde sonuç bulunamadı.'**
  String get serviceDirectoryNoResults;

  /// No description provided for @serviceDirectoryOpenMapsButton.
  ///
  /// In tr, this message translates to:
  /// **'Haritada aç'**
  String get serviceDirectoryOpenMapsButton;

  /// No description provided for @serviceDirectoryQuotaExceeded.
  ///
  /// In tr, this message translates to:
  /// **'Servis sorgusu kotası bugünlük doldu. Lütfen daha sonra tekrar deneyin.'**
  String get serviceDirectoryQuotaExceeded;

  /// No description provided for @serviceDirectoryConfigError.
  ///
  /// In tr, this message translates to:
  /// **'Bu arama şu anda bir yapılandırma sorunu nedeniyle kullanılamıyor. Lütfen daha sonra tekrar deneyin.'**
  String get serviceDirectoryConfigError;

  /// No description provided for @serviceDirectoryNetworkError.
  ///
  /// In tr, this message translates to:
  /// **'Yakındaki servisler getirilemedi. Bağlantınızı kontrol edip tekrar deneyin.'**
  String get serviceDirectoryNetworkError;

  /// No description provided for @serviceDirectoryLocationSortLabel.
  ///
  /// In tr, this message translates to:
  /// **'Konumuma göre sırala'**
  String get serviceDirectoryLocationSortLabel;

  /// No description provided for @serviceDirectoryLocationSortNeedCityHint.
  ///
  /// In tr, this message translates to:
  /// **'Sıralamak için önce şehir seçin.'**
  String get serviceDirectoryLocationSortNeedCityHint;

  /// No description provided for @serviceDirectoryLocationLoadingHint.
  ///
  /// In tr, this message translates to:
  /// **'Konum alınıyor…'**
  String get serviceDirectoryLocationLoadingHint;

  /// No description provided for @serviceDirectoryLocationActiveHint.
  ///
  /// In tr, this message translates to:
  /// **'Konumunuza göre sıralanıyor.'**
  String get serviceDirectoryLocationActiveHint;

  /// No description provided for @serviceDirectoryLocationDeniedHint.
  ///
  /// In tr, this message translates to:
  /// **'Konum izni verilmedi, {place} merkezine göre sıralanıyor.'**
  String serviceDirectoryLocationDeniedHint(String place);

  /// No description provided for @serviceDirectoryLocationServiceDisabledHint.
  ///
  /// In tr, this message translates to:
  /// **'Cihazda konum servisi kapalı, {place} merkezine göre sıralanıyor.'**
  String serviceDirectoryLocationServiceDisabledHint(String place);

  /// No description provided for @serviceDirectoryLocationDeniedForeverHint.
  ///
  /// In tr, this message translates to:
  /// **'Konum izni kalıcı olarak reddedildi, {place} merkezine göre sıralanıyor.'**
  String serviceDirectoryLocationDeniedForeverHint(String place);

  /// No description provided for @serviceDirectoryLocationUnavailableHint.
  ///
  /// In tr, this message translates to:
  /// **'Konum referansı bulunamadı, sıralama şehir adına göre yapılıyor.'**
  String get serviceDirectoryLocationUnavailableHint;

  /// No description provided for @serviceDirectoryLocationOpenSettingsButton.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlardan izin ver'**
  String get serviceDirectoryLocationOpenSettingsButton;

  /// No description provided for @serviceDirectoryDistanceMeters.
  ///
  /// In tr, this message translates to:
  /// **'{meters} m'**
  String serviceDirectoryDistanceMeters(String meters);

  /// No description provided for @serviceDirectoryDistanceKm.
  ///
  /// In tr, this message translates to:
  /// **'{km} km'**
  String serviceDirectoryDistanceKm(String km);

  /// No description provided for @thhCreatePetitionButton.
  ///
  /// In tr, this message translates to:
  /// **'THH dilekçe taslağı oluştur'**
  String get thhCreatePetitionButton;

  /// No description provided for @thhAbbreviationHint.
  ///
  /// In tr, this message translates to:
  /// **'THH — Tüketici Hakem Heyeti'**
  String get thhAbbreviationHint;

  /// No description provided for @thhScreenTitle.
  ///
  /// In tr, this message translates to:
  /// **'THH Dilekçe Taslağı'**
  String get thhScreenTitle;

  /// No description provided for @thhFaultSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'ARIZA / ŞİKAYET AÇIKLAMASI'**
  String get thhFaultSectionLabel;

  /// No description provided for @thhFaultHint.
  ///
  /// In tr, this message translates to:
  /// **'Üründe yaşadığınız sorunu anlatın…'**
  String get thhFaultHint;

  /// No description provided for @thhFaultRequired.
  ///
  /// In tr, this message translates to:
  /// **'Arıza açıklaması gerekli'**
  String get thhFaultRequired;

  /// No description provided for @thhRemedySectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'TALEP EDİLEN SEÇİMLİK HAK'**
  String get thhRemedySectionLabel;

  /// No description provided for @thhRemedyOnarim.
  ///
  /// In tr, this message translates to:
  /// **'Ücretsiz onarım'**
  String get thhRemedyOnarim;

  /// No description provided for @thhRemedyDegisim.
  ///
  /// In tr, this message translates to:
  /// **'Ayıpsız misli ile değiştirme'**
  String get thhRemedyDegisim;

  /// No description provided for @thhRemedyIndirim.
  ///
  /// In tr, this message translates to:
  /// **'Bedel indirimi'**
  String get thhRemedyIndirim;

  /// No description provided for @thhRemedyIade.
  ///
  /// In tr, this message translates to:
  /// **'Sözleşmeden dönme'**
  String get thhRemedyIade;

  /// No description provided for @thhIdentitySectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'BAŞVURU SAHİBİ BİLGİLERİ'**
  String get thhIdentitySectionLabel;

  /// No description provided for @thhPrivacyNotice.
  ///
  /// In tr, this message translates to:
  /// **'Bu bilgiler telefonundan çıkmaz, yalnız dilekçeye yazılır.'**
  String get thhPrivacyNotice;

  /// No description provided for @thhFieldAdSoyad.
  ///
  /// In tr, this message translates to:
  /// **'Ad Soyad'**
  String get thhFieldAdSoyad;

  /// No description provided for @thhFieldTckn.
  ///
  /// In tr, this message translates to:
  /// **'T.C. Kimlik No'**
  String get thhFieldTckn;

  /// No description provided for @thhFieldAdres.
  ///
  /// In tr, this message translates to:
  /// **'Adres'**
  String get thhFieldAdres;

  /// No description provided for @thhFieldTelefon.
  ///
  /// In tr, this message translates to:
  /// **'Telefon'**
  String get thhFieldTelefon;

  /// No description provided for @thhIdentityFieldRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bu alan gerekli'**
  String get thhIdentityFieldRequired;

  /// No description provided for @thhTcknInvalid.
  ///
  /// In tr, this message translates to:
  /// **'T.C. kimlik numarası 11 haneli olmalı'**
  String get thhTcknInvalid;

  /// No description provided for @thhGenerateButton.
  ///
  /// In tr, this message translates to:
  /// **'Taslağı oluştur'**
  String get thhGenerateButton;

  /// No description provided for @thhQuotaExceeded.
  ///
  /// In tr, this message translates to:
  /// **'Günde en fazla 5 taslak oluşturabilirsin. Yarın tekrar dene.'**
  String get thhQuotaExceeded;

  /// No description provided for @thhProductIncomplete.
  ///
  /// In tr, this message translates to:
  /// **'Ürün kaydında eksik bilgi var ({detail}). Ürünü düzenleyip tekrar dene.'**
  String thhProductIncomplete(String detail);

  /// No description provided for @thhGenerateFailedGeneric.
  ///
  /// In tr, this message translates to:
  /// **'Taslak oluşturulamadı: {error}'**
  String thhGenerateFailedGeneric(String error);

  /// No description provided for @thhDisclaimerLabel.
  ///
  /// In tr, this message translates to:
  /// **'HUKUKİ TAVSİYE DEĞİLDİR'**
  String get thhDisclaimerLabel;

  /// No description provided for @thhCourtWarningLabel.
  ///
  /// In tr, this message translates to:
  /// **'TÜKETİCİ MAHKEMESİ UYARISI'**
  String get thhCourtWarningLabel;

  /// No description provided for @thhCourtWarningBody.
  ///
  /// In tr, this message translates to:
  /// **'Uyuşmazlık tutarınız THH parasal sınırının üzerinde — başvurunuz Tüketici Mahkemesi\'ne yönlendirilebilir.'**
  String get thhCourtWarningBody;

  /// No description provided for @thhDraftSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'DİLEKÇE TASLAĞI'**
  String get thhDraftSectionLabel;

  /// No description provided for @thhInfoSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'BAŞVURU KANALLARI'**
  String get thhInfoSectionLabel;

  /// No description provided for @appearanceSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'Görünüm'**
  String get appearanceSectionLabel;

  /// No description provided for @appearanceCardSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Uygulamanın renk temasını seç'**
  String get appearanceCardSubtitle;

  /// No description provided for @appearanceSystemLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get appearanceSystemLabel;

  /// No description provided for @appearanceLightLabel.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get appearanceLightLabel;

  /// No description provided for @appearanceDarkLabel.
  ///
  /// In tr, this message translates to:
  /// **'Koyu'**
  String get appearanceDarkLabel;

  /// No description provided for @languageSectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get languageSectionLabel;

  /// No description provided for @languageCardSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama dilini seç'**
  String get languageCardSubtitle;

  /// No description provided for @languageSystemLabel.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz dili'**
  String get languageSystemLabel;

  /// No description provided for @languageTurkishLabel.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get languageTurkishLabel;

  /// No description provided for @languageEnglishLabel.
  ///
  /// In tr, this message translates to:
  /// **'English'**
  String get languageEnglishLabel;

  /// No description provided for @privacyPolicyRowTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik Politikası'**
  String get privacyPolicyRowTitle;

  /// No description provided for @privacyPolicyRowSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Verilerinin nasıl korunduğunu oku'**
  String get privacyPolicyRowSubtitle;

  /// No description provided for @exportVaultRowTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kasayı dışa aktar'**
  String get exportVaultRowTitle;

  /// No description provided for @exportVaultRowSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'PDF ya da CSV olarak paylaş'**
  String get exportVaultRowSubtitle;

  /// No description provided for @exportFormatSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Nasıl dışa aktaralım?'**
  String get exportFormatSheetTitle;

  /// No description provided for @exportFormatCsv.
  ///
  /// In tr, this message translates to:
  /// **'CSV (e-tablo)'**
  String get exportFormatCsv;

  /// No description provided for @exportFormatPdf.
  ///
  /// In tr, this message translates to:
  /// **'PDF (tablo)'**
  String get exportFormatPdf;

  /// No description provided for @exportEmptyVaultMessage.
  ///
  /// In tr, this message translates to:
  /// **'Kasan boş — dışa aktaracak ürün yok.'**
  String get exportEmptyVaultMessage;

  /// No description provided for @exportFailedSnackbar.
  ///
  /// In tr, this message translates to:
  /// **'Dışa aktarılamadı: {error}'**
  String exportFailedSnackbar(String error);

  /// No description provided for @exportColumnName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get exportColumnName;

  /// No description provided for @exportColumnCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get exportColumnCategory;

  /// No description provided for @exportColumnStore.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza'**
  String get exportColumnStore;

  /// No description provided for @exportColumnPurchaseDate.
  ///
  /// In tr, this message translates to:
  /// **'Satın Alma Tarihi'**
  String get exportColumnPurchaseDate;

  /// No description provided for @exportColumnAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get exportColumnAmount;

  /// No description provided for @exportColumnWarrantyEnd.
  ///
  /// In tr, this message translates to:
  /// **'Garanti Bitiş'**
  String get exportColumnWarrantyEnd;

  /// No description provided for @exportPdfTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mühür - Kasa Dökümü'**
  String get exportPdfTitle;

  /// No description provided for @exportPdfGeneratedAt.
  ///
  /// In tr, this message translates to:
  /// **'Oluşturulma: {date}'**
  String exportPdfGeneratedAt(String date);

  /// No description provided for @spendingReportRowTitle.
  ///
  /// In tr, this message translates to:
  /// **'Harcama raporu'**
  String get spendingReportRowTitle;

  /// No description provided for @spendingReportRowSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kategori ve yıl bazında özet'**
  String get spendingReportRowSubtitle;

  /// No description provided for @spendingReportTitle.
  ///
  /// In tr, this message translates to:
  /// **'Harcama Raporu'**
  String get spendingReportTitle;

  /// No description provided for @spendingYearAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get spendingYearAll;

  /// No description provided for @spendingTotalLabel.
  ///
  /// In tr, this message translates to:
  /// **'Toplam'**
  String get spendingTotalLabel;

  /// No description provided for @spendingItemCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, one {{count} ürün} other {{count} ürün}}'**
  String spendingItemCount(int count);

  /// No description provided for @spendingEmptyState.
  ///
  /// In tr, this message translates to:
  /// **'Bu dönemde ürün yok.'**
  String get spendingEmptyState;

  /// No description provided for @exitConfirmMessage.
  ///
  /// In tr, this message translates to:
  /// **'Çıkmak için tekrar basın'**
  String get exitConfirmMessage;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
