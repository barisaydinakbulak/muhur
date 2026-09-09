// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appName => 'Mühür';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get delete => 'Sil';

  @override
  String get openLabel => 'Aç';

  @override
  String get shareLabel => 'Paylaş';

  @override
  String get notNow => 'Şimdi değil';

  @override
  String get allowPermission => 'İzin ver';

  @override
  String get copyTooltip => 'Kopyala';

  @override
  String get loadingEllipsis => 'Yükleniyor…';

  @override
  String get currentlyUnavailable => 'Şimdi kullanılamıyor';

  @override
  String get comingSoonBadge => 'Çok yakında';

  @override
  String get navVault => 'Kasa';

  @override
  String get navProfile => 'Profil';

  @override
  String get bootstrapAuthError =>
      'Oturum açılamadı. Lütfen internet bağlantınızı kontrol edip uygulamayı yeniden başlatın.';

  @override
  String get welcomeTagline =>
      'Faturalarınız ve garantileriniz tek bir kasada — süresi dolmadan haber verelim.';

  @override
  String get continueWithGoogle => 'Google ile devam et';

  @override
  String get skipForNow => 'Şimdilik atla';

  @override
  String googleSignInFailed(String error) {
    return 'Google ile giriş yapılamadı: $error';
  }

  @override
  String get vaultAwaitsTitle => 'Kasan seni bekliyor';

  @override
  String vaultAwaitsBody(int count) {
    return 'Bu Google hesabına bağlı bir kasa zaten var. Ona geçersen şu anki misafir kasandaki $count ürün bu hesaba taşınmaz.';
  }

  @override
  String get orDivider => 'veya';

  @override
  String get continueWithApple => 'Apple ile devam et';

  @override
  String appleSignInFailed(String error) {
    return 'Apple ile giriş yapılamadı: $error';
  }

  @override
  String appleVaultAwaitsBody(int count) {
    return 'Bu Apple hesabına bağlı bir kasa zaten var. Ona geçersen şu anki misafir kasandaki $count ürün bu hesaba taşınmaz.';
  }

  @override
  String get switchToMyVault => 'Kasama geç';

  @override
  String vaultSwitchFailed(String error) {
    return 'Kasana geçilemedi: $error';
  }

  @override
  String continueFailed(String error) {
    return 'Devam edilemedi: $error';
  }

  @override
  String get guestBannerText => 'Misafir moddasın — kasan yalnız bu cihazda';

  @override
  String get guestBannerDismiss => 'Kapat';

  @override
  String get guestBannerSignInAction => 'Giriş yap';

  @override
  String get shareUnsupportedFile =>
      'Bu dosya türünü okuyamıyorum. PDF ya da görsel paylaşabilirsiniz.';

  @override
  String get addedToVault => 'Kasaya eklendi';

  @override
  String get sessionNotFound => 'Oturum bulunamadı. Lütfen tekrar deneyin.';

  @override
  String fileSelectFailed(String error) {
    return 'Dosya seçilemedi: $error';
  }

  @override
  String receiptScanFailed(String error) {
    return 'Fatura okunamadı: $error';
  }

  @override
  String batchScanProgressTitle(int done, int total) {
    return '$done/$total işleniyor';
  }

  @override
  String get batchScanCancelButton => 'İptal';

  @override
  String get batchScanCancellingLabel => 'İptal ediliyor…';

  @override
  String get batchStatusQueued => 'Sırada';

  @override
  String get batchStatusProcessing => 'İşleniyor…';

  @override
  String get batchStatusSuccess => 'Okundu';

  @override
  String batchStatusSuccessWithStore(String store) {
    return '$store faturası okundu';
  }

  @override
  String get batchStatusError => 'Okunamadı';

  @override
  String get batchStatusLimitSkipped => 'Limit doldu, işlenmedi';

  @override
  String get batchStatusCancelled => 'İptal edildi';

  @override
  String get batchSkipButton => 'Atla';

  @override
  String batchLimitInfoMessage(int processed, int skipped) {
    return '$processed belge işlendi, $skipped tanesi için limit doldu';
  }

  @override
  String batchSummarySnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün kasana eklendi',
      one: '$count ürün kasana eklendi',
    );
    return '$_temp0';
  }

  @override
  String batchSummaryWithErrorsSnackbar(int count, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün kasana eklendi',
      one: '$count ürün kasana eklendi',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed belge okunamadı',
      one: '$failed belge okunamadı',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get emptyVaultTitle => 'Kasanız henüz boş';

  @override
  String get emptyVaultSubtitle =>
      'Aşağıdaki + butonuna dokunarak ilk ürününüzü ekleyin.';

  @override
  String inboxPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count e-posta faturası onay bekliyor',
      one: '$count e-posta faturası onay bekliyor',
    );
    return '$_temp0';
  }

  @override
  String failedInboxCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count e-posta okunamadı',
      one: '$count e-posta okunamadı',
    );
    return '$_temp0';
  }

  @override
  String get failedInboxDialogTitle => 'Okunamayan e-postalar';

  @override
  String get inboxFailedReasonNoAttachment => 'Ekinde fatura yoktu';

  @override
  String get inboxFailedReasonParseFailed => 'Belge okunamadı';

  @override
  String get clearAction => 'Temizle';

  @override
  String get closeAction => 'Kapat';

  @override
  String get failedInboxCleared => 'Kayıtlar temizlendi';

  @override
  String warrantyEndingSoon(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürünün garantisi $days gün içinde bitiyor',
      one: '$count ürünün garantisi $days gün içinde bitiyor',
    );
    return '$_temp0';
  }

  @override
  String planLimitBanner(int count, int limit) {
    return 'Kasanda $count/$limit ürün — sınırsız için Pro';
  }

  @override
  String get upcomingWarrantiesLabel => 'YAKLAŞAN GARANTİLER';

  @override
  String allProductsLabel(int count) {
    return 'TÜM ÜRÜNLER · $count';
  }

  @override
  String get allProductsLabelBase => 'TÜM ÜRÜNLER';

  @override
  String get vaultSearchTooltip => 'Ara';

  @override
  String get vaultSearchPlaceholder => 'Ürün, mağaza veya marka ara';

  @override
  String get vaultFilterAllChip => 'Tümü';

  @override
  String get vaultCategoryLabel => 'KATEGORİ';

  @override
  String get vaultWarrantyStatusLabel => 'GARANTİ DURUMU';

  @override
  String get vaultWarrantyStatusUpcoming => 'Yaklaşan';

  @override
  String get vaultWarrantyStatusExpired => 'Süresi dolmuş';

  @override
  String get vaultWarrantyStatusActive => 'Aktif';

  @override
  String get vaultSearchEmptyTitle => 'Sonuç bulunamadı';

  @override
  String get vaultSearchEmptySubtitle =>
      'Farklı bir arama terimi deneyin veya filtreleri temizleyin.';

  @override
  String daysRemainingChip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün',
      one: '$count gün',
    );
    return '$_temp0';
  }

  @override
  String get warrantyRingDaySuffix => 'g';

  @override
  String get warrantyRingDaysLeftCaption => 'GÜN KALDI';

  @override
  String heroProductCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
      one: '$count ürün',
    );
    return '$_temp0';
  }

  @override
  String get heroValueCaption => 'Kasandaki değer';

  @override
  String heroSummaryLine(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
      one: '$count ürün',
    );
    return '$_temp0 · en yakın bitiş $days gün';
  }

  @override
  String heroTotalValueLabel(String amount) {
    return 'Toplam değer $amount';
  }

  @override
  String heroFreeQuotaChip(int count, int limit) {
    return '$count/$limit ürün';
  }

  @override
  String heroFreeQuotaTooltip(int limit) {
    return 'Ücretsiz planda $limit ürüne kadar ekleyebilirsin — sınırsız için Pro';
  }

  @override
  String get vaultAllSafeTitle => 'Tüm garantilerin güvende';

  @override
  String vaultAllSafeSubtitle(String date) {
    return 'En yakın bitiş: $date';
  }

  @override
  String get detailsSectionLabel => 'DETAYLAR';

  @override
  String get googleConnected => 'Google hesabınıza bağlandı';

  @override
  String get appleConnected => 'Apple hesabınıza bağlandı';

  @override
  String connectFailed(String error) {
    return 'Bağlanılamadı: $error';
  }

  @override
  String get accountInUseTitle => 'Bu Google hesabı zaten kullanımda';

  @override
  String accountInUseBody(int count) {
    return 'Bu Google hesabı başka bir kasaya bağlı. Mevcut Google hesabındaki kasana geçersen, bu cihazdaki $count ürünlük anonim kasaya bir daha erişemezsin.';
  }

  @override
  String get appleAccountInUseTitle => 'Bu Apple hesabı zaten kullanımda';

  @override
  String appleAccountInUseBody(int count) {
    return 'Bu Apple hesabı başka bir kasaya bağlı. Mevcut Apple hesabındaki kasana geçersen, bu cihazdaki $count ürünlük anonim kasaya bir daha erişemezsin.';
  }

  @override
  String get switchToExistingAccount => 'Mevcut hesabımdaki kasaya geç';

  @override
  String switchFailed(String error) {
    return 'Geçiş yapılamadı: $error';
  }

  @override
  String signOutFailed(String error) {
    return 'Çıkış yapılamadı: $error';
  }

  @override
  String get signedOutConfirmation => 'Çıkış yapıldı';

  @override
  String get signOut => 'Çıkış yap';

  @override
  String get guestUserTitle => 'Misafir kullanıcı';

  @override
  String get unknownUser => 'Kullanıcı';

  @override
  String get guestVaultSubtitle => 'Kasan yalnızca bu cihazda saklanıyor';

  @override
  String get muhurProTitle => 'Mühür Pro';

  @override
  String get emailIngestTitle => 'E-posta ile ekle';

  @override
  String get connectGoogleForEmailSubtitle =>
      'Kalıcı e-posta adresin için önce Google ile bağlan';

  @override
  String get emailAddressPermanentNote =>
      'Bu adres hesabına bağlıdır — değişmez';

  @override
  String get copiedSnackbar => 'Kopyalandı';

  @override
  String get backupVaultTitle => 'Kasanı yedekle';

  @override
  String get backupVaultBody =>
      'Google hesabınla bağlanırsan kasan telefon değişse bile korunur.';

  @override
  String get connectWithGoogle => 'Google ile bağlan';

  @override
  String get connectWithApple => 'Apple ile bağlan';

  @override
  String get deleteAccountMenuTitle => 'Hesabı sil';

  @override
  String get deleteAccountWarningTitleLinked => 'Hesabını sil';

  @override
  String get deleteAccountWarningTitleGuest => 'Kasanı sil';

  @override
  String deleteAccountWarningBodyLinked(int count, String email) {
    return '$count ürün, bunlara ait tüm belgeler ve $email adresine bağlı kasan kalıcı olarak silinecek. Bu işlem geri alınamaz.';
  }

  @override
  String deleteAccountWarningBodyGuest(int count) {
    return '$count ürün ve bunlara ait tüm belgeler dahil kasan kalıcı olarak silinecek. Bu işlem geri alınamaz.';
  }

  @override
  String get deleteAccountWarningContinue => 'Devam et';

  @override
  String get deleteAccountConfirmTitle => 'Son adım';

  @override
  String get deleteAccountConfirmWord => 'SİL';

  @override
  String deleteAccountConfirmInstruction(String word) {
    return 'Onaylamak için kutuya \"$word\" yaz';
  }

  @override
  String get deleteAccountConfirmButton => 'Kalıcı olarak sil';

  @override
  String get deleteAccountDeletingLabel => 'Siliniyor…';

  @override
  String get deleteAccountSuccessSnackbar =>
      'Kasan ve tüm verilerin kalıcı olarak silindi';

  @override
  String deleteAccountFailed(String error) {
    return 'Hesap silinemedi: $error';
  }

  @override
  String get retryLabel => 'Tekrar dene';

  @override
  String get deleteProductTitle => 'Ürünü sil';

  @override
  String deleteProductBody(String name) {
    return '\"$name\" kasadan kalıcı olarak silinecek. Emin misiniz?';
  }

  @override
  String deleteFailed(String error) {
    return 'Silinemedi: $error';
  }

  @override
  String notifPrefSaveFailed(String error) {
    return 'Bildirim tercihi kaydedilemedi: $error';
  }

  @override
  String documentOpenFailed(String error) {
    return 'Belge açılamadı: $error';
  }

  @override
  String documentShareFailed(String error) {
    return 'Paylaşılamadı: $error';
  }

  @override
  String get labelStore => 'Mağaza';

  @override
  String get labelCategory => 'Kategori';

  @override
  String get labelPurchaseDate => 'Satın alma tarihi';

  @override
  String get labelAmount => 'Tutar';

  @override
  String get labelWarrantyDuration => 'Garanti süresi';

  @override
  String monthsSuffix(int months) {
    return '$months ay';
  }

  @override
  String get labelWarrantyEnd => 'Garanti bitiş';

  @override
  String get labelBrand => 'Marka';

  @override
  String get labelModel => 'Model';

  @override
  String get labelSerialNumber => 'Seri No';

  @override
  String get noDocumentAttached => 'Bu ürüne bağlı bir belge yok';

  @override
  String get pdfDocumentLabel => 'PDF belge';

  @override
  String get warrantyNotificationsLabel => 'GARANTİ BİLDİRİMLERİ';

  @override
  String get notify60Label => '60 gün kala';

  @override
  String get notify30Label => '30 gün kala';

  @override
  String get notify7Label => '7 gün kala';

  @override
  String get maintenanceSectionLabel => 'PERİYODİK BAKIM';

  @override
  String get maintenanceOffLabel => 'Kapalı';

  @override
  String maintenanceNextDateLabel(String date) {
    return 'Sıradaki bakım: $date';
  }

  @override
  String get maintenanceMarkDoneButton => 'Bakımı bugün yaptırdım';

  @override
  String get maintenancePickDateButton => 'Farklı tarih seç';

  @override
  String get maintenanceMarkDoneSnackbar => 'Bakım tarihi güncellendi';

  @override
  String maintenanceSaveFailed(String error) {
    return 'Bakım ayarı kaydedilemedi: $error';
  }

  @override
  String get maintenanceNoReminders => 'Bu ürün için bakım hatırlatıcısı yok.';

  @override
  String get maintenanceAddReminderButton => 'Hatırlatıcı ekle';

  @override
  String get maintenanceDefaultReminderName => 'Bakım';

  @override
  String get maintenanceReminderNameLabel => 'Hatırlatıcı adı';

  @override
  String get maintenanceReminderNameHint =>
      'Örn. Muayene, Kasko, Filtre değişimi';

  @override
  String get maintenanceIntervalLabel => 'Aralık';

  @override
  String get maintenanceReminderDeleteTooltip => 'Hatırlatıcıyı sil';

  @override
  String get maintenanceReminderSaveButton => 'Ekle';

  @override
  String maintenanceReminderLimitReached(int max) {
    return 'Bir ürüne en fazla $max hatırlatıcı eklenebilir.';
  }

  @override
  String get maintenanceSuggestTitle => 'Bakım hatırlatıcısı kuralım mı?';

  @override
  String get maintenanceSuggestSubtitle =>
      'Seçtiklerin ürünle birlikte kaydedilir; bakım zamanı yaklaşınca bildirim alırsın.';

  @override
  String maintenanceSuggestChipLabel(String name, int months) {
    return '$name · $months ay';
  }

  @override
  String get documentViewerTitle => 'Belge';

  @override
  String get receiptApprovalTitle => 'Fatura Onayı';

  @override
  String get addProductTitle => 'Ürün Ekle';

  @override
  String get fieldProductName => 'Ürün adı *';

  @override
  String get validationProductNameRequired => 'Ürün adı gerekli';

  @override
  String get hintProductName => 'Örn. MacBook Air M3';

  @override
  String get fieldStore => 'Mağaza *';

  @override
  String get validationStoreRequired => 'Mağaza gerekli';

  @override
  String get hintStore => 'Örn. Apple';

  @override
  String get fieldDate => 'Tarih *';

  @override
  String get fieldAmount => 'Tutar (₺) *';

  @override
  String get validationAmountInvalid => 'Geçerli bir tutar girin';

  @override
  String get categoryLabel => 'KATEGORİ';

  @override
  String get fieldWarrantyMonths => 'Garanti süresi (ay)';

  @override
  String warrantyTableHelperNote(String brand, int months) {
    return '$brand standart garantisi: $months ay';
  }

  @override
  String get validationMonthsInvalid => 'Geçerli bir ay sayısı girin';

  @override
  String get hintWarrantyMonths => 'Örn. 12';

  @override
  String get optionalDetailsLabel => 'Detaylar (opsiyonel)';

  @override
  String productSaveFailed(String error) {
    return 'Kaydedilemedi: $error';
  }

  @override
  String get addToVaultButton => 'Kasaya ekle';

  @override
  String get documentPreviewLabel => 'Belge önizlemesi';

  @override
  String get receiptRead => 'Fatura okundu ✓';

  @override
  String receiptReadByModel(String model) {
    return 'Fatura okundu — $model';
  }

  @override
  String get notAReceiptWarning =>
      'Bu bir fatura/fiş gibi görünmüyor. Alanları elle doldurup yine de devam edebilirsiniz.';

  @override
  String get lowConfidenceFieldWarning =>
      '⚠ Bu alan net okunamadı — kontrol et';

  @override
  String get documentMissingBanner =>
      'Belge yok — bilgiler e-postadan çıkarıldı';

  @override
  String get noWarrantyProductBanner =>
      'Bu belgede garanti takibi gereken bir ürün görünmüyor — yine de kaydetmek istersen alanları elle doldurabilirsin';

  @override
  String get addDocumentButton => 'Belge ekle';

  @override
  String get documentAttachedSnackbar => 'Belge eklendi';

  @override
  String documentAttachFailed(String error) {
    return 'Belge eklenemedi: $error';
  }

  @override
  String get editProductTitle => 'Ürün Düzenle';

  @override
  String get editProductTooltip => 'Düzenle';

  @override
  String get editProductSaveButton => 'Kaydet';

  @override
  String get editProductFieldAmount => 'Tutar *';

  @override
  String get editProductFieldCurrency => 'Para birimi';

  @override
  String get editProductValidationWarrantyInvalid =>
      'Geçerli bir garanti süresi girin (1-600 ay)';

  @override
  String get editProductSavedSnackbar => 'Ürün güncellendi';

  @override
  String get scanSheetTitle => 'Nasıl ekleyelim?';

  @override
  String get scanSheetSubtitle =>
      'Belgeyi okutmak en hızlısı — alanları yapay zekâ doldurur';

  @override
  String get scanCamera => 'Fatura tara (kamera)';

  @override
  String get scanCameraSubtitle => 'Belgeyi çek, alanlar kendiliğinden dolsun';

  @override
  String get scanRecommendedBadge => 'ÖNERİLEN';

  @override
  String get scanGallery => 'Galeriden seç';

  @override
  String get scanGallerySubtitle =>
      'Birden fazla görsel seçebilirsin — toplu tarama';

  @override
  String get scanPdf => 'PDF seç';

  @override
  String get scanPdfSubtitle => 'Birden fazla PDF seçebilirsin — toplu tarama';

  @override
  String get scanManual => 'Elle ekle';

  @override
  String get scanManualSubtitle => 'Belge yok — alanları kendin doldur';

  @override
  String get savingLabel => 'Kaydediliyor…';

  @override
  String get proComingSoonSnackbar =>
      'Çok yakında — Pro satışa açıldığında haber vereceğiz';

  @override
  String get proSignInPromptSnackbar =>
      'Satın almadan önce Google ile giriş yap — Pro üyeliğin hesabına bağlansın';

  @override
  String get proSignInRequiredSnackbar =>
      'Giriş yapılmadı — satın alma başlatılmadı';

  @override
  String get proSubtitle => 'Kasanın sınırını kaldır, her şeyini güvenceye al';

  @override
  String proFeatureUnlimited(int limit) {
    return 'Sınırsız ürün (ücretsizde $limit)';
  }

  @override
  String get proFeatureUnlimitedBatchScan =>
      'Sınırsız toplu tarama (ücretsizde tek seferde 5 belge)';

  @override
  String get proFeatureNoWatermark => 'Filigransız Doğrulama Kartı';

  @override
  String get proFeatureBackupExport => 'Kasayı dışa aktar (PDF/CSV)';

  @override
  String get proFeatureSpendingReport => 'Kategori/tarih bazlı harcama raporu';

  @override
  String get proBadgeLabel => 'PRO';

  @override
  String get proGateExportTitle => 'Dışa aktarma Pro\'da';

  @override
  String get proGateExportSubtitle =>
      'Kasanın tamamını PDF ya da CSV olarak indir';

  @override
  String get proGateReportTitle => 'Harcama raporu Pro\'da';

  @override
  String get proGateReportSubtitle =>
      'Kategori ve yıl bazında ne harcadığını gör';

  @override
  String get proUnlockedTitle => 'Mühür Pro etkin!';

  @override
  String get proUnlockedSubtitle => 'Artık kasanda şunlar açık:';

  @override
  String get proUnlockedContinueButton => 'Harika, devam et';

  @override
  String get proActiveLabel => 'Pro aktif';

  @override
  String proActiveExpirySubtitle(String date) {
    return 'Yenileme: $date';
  }

  @override
  String get proActiveNoExpirySubtitle => 'Aboneliğin aktif';

  @override
  String get proManageSubscriptionAction => 'Yönet';

  @override
  String get proActivePlanMonthly => 'Pro aktif — Aylık plan';

  @override
  String get proActivePlanYearly => 'Pro aktif — Yıllık plan';

  @override
  String get proYearlyTopPlanNote =>
      'Zaten en kapsamlı plandasın — yapılacak bir yükseltme yok';

  @override
  String get switchToYearlyButton => 'Yıllığa geç';

  @override
  String get proSwitchProrationNote =>
      'Kalan aylık süren yıllık plana aktarılır — aynı dönem için iki kez ödemezsin';

  @override
  String get proSwitchToYearlySuccessSnackbar => 'Yıllık plana geçildi';

  @override
  String get planMonthly => 'Aylık';

  @override
  String get planYearly => 'Yıllık';

  @override
  String get upgradeToProButton => 'Pro\'ya geç';

  @override
  String get cancelAnytimeNote => 'İstediğin an iptal · Google Play üzerinden';

  @override
  String get cancelAnytimeNoteIos =>
      'İstediğin an iptal · Apple hesabından yönet';

  @override
  String get restorePurchasesAction => 'Satın alımları geri yükle';

  @override
  String get proTermsOfUseAction => 'Kullanım Şartları';

  @override
  String get proPrivacyPolicyAction => 'Gizlilik Politikası';

  @override
  String get proPurchaseSuccessSnackbar => 'Mühür Pro etkinleştirildi';

  @override
  String get proPurchaseErrorSnackbar =>
      'Satın alma tamamlanamadı, tekrar dene';

  @override
  String get restoreSuccessSnackbar => 'Satın alımların geri yüklendi';

  @override
  String get restoreNothingFoundSnackbar =>
      'Geri yüklenecek bir satın alma bulunamadı';

  @override
  String get notifPermissionTitle => 'Garantin bitmeden haber verelim mi?';

  @override
  String get notifPermissionBody =>
      'Garanti süresi dolmadan 60, 30 ve 7 gün kala sana bildirim gönderelim. İstediğin zaman ürün detayındaki \"Garanti bildirimleri\" kartından kapatabilirsin.';

  @override
  String get notifPermissionBlockedWarning =>
      'Bildirim izni verilmedi — bu ürün için hatırlatma gönderilemez.';

  @override
  String get notifPermissionEnableButton => 'İzin ver';

  @override
  String get onboardingSkip => 'Atla';

  @override
  String get onboardingStart => 'Başla';

  @override
  String get onboardingNext => 'İleri';

  @override
  String get onboardingTitle1 => 'Fişini çek, gerisini bırak';

  @override
  String get onboardingBody1 =>
      'Kamerayla ya da galeriden tara — tek fiş ya da onlarcasını birden; yapay zekâ ürün, tutar ve garanti bilgisini senin için okur.';

  @override
  String get onboardingTitle2 => 'Garantin bitmeden haber veririz';

  @override
  String get onboardingBody2 =>
      'Süre dolmadan 60, 30 ve 7 gün kala hatırlatırız — hiçbir garanti gözden kaçmaz.';

  @override
  String get onboardingTitle3 => 'Bakımını da unutmayız';

  @override
  String get onboardingBody3 =>
      'Kombiden araç muayenesine, dilediğin aralıkla bakım hatırlatıcısı kur — garanti bitse bile cihazın bakımsız kalmaz.';

  @override
  String get onboardingTitle4 => 'Sorun çıkarsa yanındayız';

  @override
  String get onboardingBody4 =>
      'En yakın yetkili servisi bul, gerekirse hazır THH dilekçe taslağını bir dokunuşla oluştur.';

  @override
  String get onboardingTitle5 => 'İkinci elde güven ver';

  @override
  String get onboardingBody5 =>
      'Ürününü satarken garantisinin gerçek olduğunu kanıtlayan Doğrulama Kartı\'nı paylaş.';

  @override
  String get onboardingTitle6 => 'Belgen hep yanında';

  @override
  String get onboardingBody6 =>
      'Kasandaki her fatura tek dokunuşla açılır, aranır, dışa aktarılır ya da paylaşılır.';

  @override
  String get feedbackMenuTitle => 'Geri bildirim gönder';

  @override
  String get rateAppMenuTitle => 'Uygulamayı değerlendir';

  @override
  String get feedbackScreenTitle => 'Geri Bildirim';

  @override
  String get feedbackCategoryLabel => 'KATEGORİ';

  @override
  String get feedbackCategoryBug => 'Hata';

  @override
  String get feedbackCategorySuggestion => 'Öneri';

  @override
  String get feedbackCategoryOther => 'Diğer';

  @override
  String get feedbackMessageLabel => 'Mesajın';

  @override
  String get feedbackMessageHint =>
      'Neyin yanlış gittiğini ya da ne istediğini anlat...';

  @override
  String get feedbackMessageRequired => 'Lütfen bir mesaj yaz';

  @override
  String get feedbackContactMeLabel => 'E-postamla iletişime geçilebilir';

  @override
  String get feedbackEmailHint => 'ornek@eposta.com';

  @override
  String get feedbackEmailRequired => 'E-posta adresi gerekli';

  @override
  String get feedbackSendButton => 'Gönder';

  @override
  String feedbackSendFailed(String error) {
    return 'Gönderilemedi: $error';
  }

  @override
  String get feedbackSentSnackbar => 'Geri bildirimin için teşekkürler';

  @override
  String get aiResultWrongLink => 'Sonuç hatalı mıydı?';

  @override
  String aiFeedbackContextMessage(String model) {
    return 'Fatura Onayı ekranında AI sonucu hatalıydı. Model: $model\n\nDetay:\n';
  }

  @override
  String get verificationCardCreateButton => 'Doğrulama Kartı oluştur';

  @override
  String get verificationCardSheetTitle => 'Doğrulama Kartı';

  @override
  String get verificationCardSheetSubtitle =>
      'İkinci el satışta paylaş — alıcıya faturaya göre bilgi ve kalan garantiyi gösterir.';

  @override
  String get verificationCardShowAmountLabel => 'Tutarı göster';

  @override
  String get verificationCardShowSerialLabel => 'Seri numarasını göster';

  @override
  String verificationCardGenerateFailed(String error) {
    return 'Kart oluşturulamadı: $error';
  }

  @override
  String get verificationCardBrandTag => 'Mühür ile kayıt altında';

  @override
  String get verificationCardRemainingWarrantyLabel => 'KALAN GARANTİ';

  @override
  String get verificationCardWarrantyStatusLabel => 'GARANTİ DURUMU';

  @override
  String get verificationCardWarrantyEnded => 'Garanti sona erdi';

  @override
  String get verificationCardWatermark => 'Mühür ile oluşturuldu';

  @override
  String verificationCardColophon(String date) {
    return 'Bu kart, kullanıcının Mühür kasasındaki faturadan üretilmiştir. Oluşturma: $date';
  }

  @override
  String get authorizedServiceSectionLabel => 'YETKİLİ SERVİS';

  @override
  String authorizedServicePageLabel(String brand) {
    return '$brand yetkili servis sayfası';
  }

  @override
  String authorizedServiceSearchLabel(String brand) {
    return '$brand yetkili servisini ara';
  }

  @override
  String get authorizedServiceOpenFailed => 'Açılamadı';

  @override
  String serviceDirectoryTitle(String brand) {
    return '$brand Yetkili Servis';
  }

  @override
  String get serviceDirectoryOfficialSupportLabel =>
      'MARKANIN RESMİ DESTEK KANALLARI';

  @override
  String get serviceDirectoryNoSupportLine =>
      'Bu marka için kayıtlı destek hattı yok.';

  @override
  String get serviceDirectoryCallButton => 'Ara';

  @override
  String get serviceDirectoryWhatsappButton => 'WhatsApp';

  @override
  String get serviceDirectoryVerifyHereLabel =>
      'Yetkili servisini buradan doğrula';

  @override
  String serviceDirectoryFinderActionLabel(String brand, String city) {
    return '$brand yetkili servisleri — $city';
  }

  @override
  String get serviceDirectoryFinderPickCityLabel => 'Şehir seç';

  @override
  String get serviceDirectoryNearbyLabel =>
      'YAKINDAKİ SERVİSLER (ARAMA SONUCU)';

  @override
  String get serviceDirectoryNearbyExpandHint => 'Listeyi görmek için dokunun.';

  @override
  String get serviceDirectoryCityFieldPlaceholder => 'Şehir seçin';

  @override
  String get serviceDirectoryCityPickerTitle => 'Şehir seç';

  @override
  String get serviceDirectorySearchCityHint => 'Şehir ara';

  @override
  String get serviceDirectoryBackToCitiesTooltip => 'Şehirlere dön';

  @override
  String serviceDirectoryDistrictPickerTitle(String city) {
    return '$city - ilçe seç';
  }

  @override
  String get serviceDirectorySearchDistrictHint => 'İlçe ara';

  @override
  String serviceDirectoryWholeCityOption(String city) {
    return 'Tüm $city (ilçe belirtmeden)';
  }

  @override
  String get serviceDirectorySideAnadolu => 'Anadolu Yakası';

  @override
  String get serviceDirectorySideAvrupa => 'Avrupa Yakası';

  @override
  String get serviceDirectoryNoDistrictResults => 'Bu aramaya uyan ilçe yok.';

  @override
  String get serviceDirectoryEmptyCityPrompt =>
      'Sonuçları görmek için bir şehir seçin.';

  @override
  String get serviceDirectoryDisclaimerBanner =>
      'Bu sonuçlar arama motorundan derlenir; Mühür bu işletmelerin yetkili servis olduğunu doğrulamaz. Yetkisiz serviste yaptırılan tamir garantinizi düşürebilir — yetkili olduğunu markanın kendi sayfasından teyit edin.';

  @override
  String get serviceDirectoryNoResults => 'Bu şehirde sonuç bulunamadı.';

  @override
  String get serviceDirectoryOpenMapsButton => 'Haritada aç';

  @override
  String get serviceDirectoryQuotaExceeded =>
      'Servis sorgusu kotası bugünlük doldu. Lütfen daha sonra tekrar deneyin.';

  @override
  String get serviceDirectoryConfigError =>
      'Bu arama şu anda bir yapılandırma sorunu nedeniyle kullanılamıyor. Lütfen daha sonra tekrar deneyin.';

  @override
  String get serviceDirectoryNetworkError =>
      'Yakındaki servisler getirilemedi. Bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get serviceDirectoryLocationSortLabel => 'Konumuma göre sırala';

  @override
  String get serviceDirectoryLocationSortNeedCityHint =>
      'Sıralamak için önce şehir seçin.';

  @override
  String get serviceDirectoryLocationLoadingHint => 'Konum alınıyor…';

  @override
  String get serviceDirectoryLocationActiveHint =>
      'Konumunuza göre sıralanıyor.';

  @override
  String serviceDirectoryLocationDeniedHint(String place) {
    return 'Konum izni verilmedi, $place merkezine göre sıralanıyor.';
  }

  @override
  String serviceDirectoryLocationServiceDisabledHint(String place) {
    return 'Cihazda konum servisi kapalı, $place merkezine göre sıralanıyor.';
  }

  @override
  String serviceDirectoryLocationDeniedForeverHint(String place) {
    return 'Konum izni kalıcı olarak reddedildi, $place merkezine göre sıralanıyor.';
  }

  @override
  String get serviceDirectoryLocationUnavailableHint =>
      'Konum referansı bulunamadı, sıralama şehir adına göre yapılıyor.';

  @override
  String get serviceDirectoryLocationOpenSettingsButton =>
      'Ayarlardan izin ver';

  @override
  String serviceDirectoryDistanceMeters(String meters) {
    return '$meters m';
  }

  @override
  String serviceDirectoryDistanceKm(String km) {
    return '$km km';
  }

  @override
  String get thhCreatePetitionButton => 'THH dilekçe taslağı oluştur';

  @override
  String get thhAbbreviationHint => 'THH — Tüketici Hakem Heyeti';

  @override
  String get thhScreenTitle => 'THH Dilekçe Taslağı';

  @override
  String get thhFaultSectionLabel => 'ARIZA / ŞİKAYET AÇIKLAMASI';

  @override
  String get thhFaultHint => 'Üründe yaşadığınız sorunu anlatın…';

  @override
  String get thhFaultRequired => 'Arıza açıklaması gerekli';

  @override
  String get thhRemedySectionLabel => 'TALEP EDİLEN SEÇİMLİK HAK';

  @override
  String get thhRemedyOnarim => 'Ücretsiz onarım';

  @override
  String get thhRemedyDegisim => 'Ayıpsız misli ile değiştirme';

  @override
  String get thhRemedyIndirim => 'Bedel indirimi';

  @override
  String get thhRemedyIade => 'Sözleşmeden dönme';

  @override
  String get thhIdentitySectionLabel => 'BAŞVURU SAHİBİ BİLGİLERİ';

  @override
  String get thhPrivacyNotice =>
      'Bu bilgiler telefonundan çıkmaz, yalnız dilekçeye yazılır.';

  @override
  String get thhFieldAdSoyad => 'Ad Soyad';

  @override
  String get thhFieldTckn => 'T.C. Kimlik No';

  @override
  String get thhFieldAdres => 'Adres';

  @override
  String get thhFieldTelefon => 'Telefon';

  @override
  String get thhIdentityFieldRequired => 'Bu alan gerekli';

  @override
  String get thhTcknInvalid => 'T.C. kimlik numarası 11 haneli olmalı';

  @override
  String get thhGenerateButton => 'Taslağı oluştur';

  @override
  String get thhQuotaExceeded =>
      'Günde en fazla 5 taslak oluşturabilirsin. Yarın tekrar dene.';

  @override
  String thhProductIncomplete(String detail) {
    return 'Ürün kaydında eksik bilgi var ($detail). Ürünü düzenleyip tekrar dene.';
  }

  @override
  String thhGenerateFailedGeneric(String error) {
    return 'Taslak oluşturulamadı: $error';
  }

  @override
  String get thhDisclaimerLabel => 'HUKUKİ TAVSİYE DEĞİLDİR';

  @override
  String get thhCourtWarningLabel => 'TÜKETİCİ MAHKEMESİ UYARISI';

  @override
  String get thhCourtWarningBody =>
      'Uyuşmazlık tutarınız THH parasal sınırının üzerinde — başvurunuz Tüketici Mahkemesi\'ne yönlendirilebilir.';

  @override
  String get thhDraftSectionLabel => 'DİLEKÇE TASLAĞI';

  @override
  String get thhInfoSectionLabel => 'BAŞVURU KANALLARI';

  @override
  String get appearanceSectionLabel => 'Görünüm';

  @override
  String get appearanceCardSubtitle => 'Uygulamanın renk temasını seç';

  @override
  String get appearanceSystemLabel => 'Sistem';

  @override
  String get appearanceLightLabel => 'Açık';

  @override
  String get appearanceDarkLabel => 'Koyu';

  @override
  String get languageSectionLabel => 'Dil';

  @override
  String get languageCardSubtitle => 'Uygulama dilini seç';

  @override
  String get languageSystemLabel => 'Cihaz dili';

  @override
  String get languageTurkishLabel => 'Türkçe';

  @override
  String get languageEnglishLabel => 'English';

  @override
  String get privacyPolicyRowTitle => 'Gizlilik Politikası';

  @override
  String get privacyPolicyRowSubtitle => 'Verilerinin nasıl korunduğunu oku';

  @override
  String get exportVaultRowTitle => 'Kasayı dışa aktar';

  @override
  String get exportVaultRowSubtitle => 'PDF ya da CSV olarak paylaş';

  @override
  String get exportFormatSheetTitle => 'Nasıl dışa aktaralım?';

  @override
  String get exportFormatCsv => 'CSV (e-tablo)';

  @override
  String get exportFormatPdf => 'PDF (tablo)';

  @override
  String get exportEmptyVaultMessage => 'Kasan boş — dışa aktaracak ürün yok.';

  @override
  String exportFailedSnackbar(String error) {
    return 'Dışa aktarılamadı: $error';
  }

  @override
  String get exportColumnName => 'Ad';

  @override
  String get exportColumnCategory => 'Kategori';

  @override
  String get exportColumnStore => 'Mağaza';

  @override
  String get exportColumnPurchaseDate => 'Satın Alma Tarihi';

  @override
  String get exportColumnAmount => 'Tutar';

  @override
  String get exportColumnWarrantyEnd => 'Garanti Bitiş';

  @override
  String get exportPdfTitle => 'Mühür - Kasa Dökümü';

  @override
  String exportPdfGeneratedAt(String date) {
    return 'Oluşturulma: $date';
  }

  @override
  String get spendingReportRowTitle => 'Harcama raporu';

  @override
  String get spendingReportRowSubtitle => 'Kategori ve yıl bazında özet';

  @override
  String get spendingReportTitle => 'Harcama Raporu';

  @override
  String get spendingYearAll => 'Tümü';

  @override
  String get spendingTotalLabel => 'Toplam';

  @override
  String spendingItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
      one: '$count ürün',
    );
    return '$_temp0';
  }

  @override
  String get spendingEmptyState => 'Bu dönemde ürün yok.';

  @override
  String get exitConfirmMessage => 'Çıkmak için tekrar basın';
}
