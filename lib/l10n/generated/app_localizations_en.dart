// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Mühür';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get openLabel => 'Open';

  @override
  String get shareLabel => 'Share';

  @override
  String get notNow => 'Not now';

  @override
  String get allowPermission => 'Allow';

  @override
  String get copyTooltip => 'Copy';

  @override
  String get loadingEllipsis => 'Loading…';

  @override
  String get currentlyUnavailable => 'Not available right now';

  @override
  String get comingSoonBadge => 'Coming soon';

  @override
  String get navVault => 'Vault';

  @override
  String get navProfile => 'Profile';

  @override
  String get bootstrapAuthError =>
      'Couldn\'t sign in. Please check your internet connection and restart the app.';

  @override
  String get welcomeTagline =>
      'Your receipts and warranties in one vault — we\'ll let you know before they expire.';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get skipForNow => 'Skip for now';

  @override
  String googleSignInFailed(String error) {
    return 'Couldn\'t sign in with Google: $error';
  }

  @override
  String get vaultAwaitsTitle => 'Your vault is waiting';

  @override
  String vaultAwaitsBody(int count) {
    return 'A vault is already linked to this Google account. If you switch to it, the $count products in your current guest vault won\'t move over.';
  }

  @override
  String get orDivider => 'or';

  @override
  String get continueWithApple => 'Continue with Apple';

  @override
  String appleSignInFailed(String error) {
    return 'Couldn\'t sign in with Apple: $error';
  }

  @override
  String appleVaultAwaitsBody(int count) {
    return 'A vault is already linked to this Apple account. If you switch to it, the $count products in your current guest vault won\'t move over.';
  }

  @override
  String get switchToMyVault => 'Switch to my vault';

  @override
  String vaultSwitchFailed(String error) {
    return 'Couldn\'t switch to your vault: $error';
  }

  @override
  String continueFailed(String error) {
    return 'Couldn\'t continue: $error';
  }

  @override
  String get guestBannerText =>
      'Guest mode — your vault lives only on this device';

  @override
  String get guestBannerDismiss => 'Dismiss';

  @override
  String get guestBannerSignInAction => 'Sign in';

  @override
  String get shareUnsupportedFile =>
      'I can\'t read this file type. Try sharing a PDF or an image.';

  @override
  String get addedToVault => 'Added to your vault';

  @override
  String get sessionNotFound => 'No active session found. Please try again.';

  @override
  String fileSelectFailed(String error) {
    return 'Couldn\'t pick the file: $error';
  }

  @override
  String receiptScanFailed(String error) {
    return 'Couldn\'t read the receipt: $error';
  }

  @override
  String batchScanProgressTitle(int done, int total) {
    return '$done/$total processing';
  }

  @override
  String get batchScanCancelButton => 'Cancel';

  @override
  String get batchScanCancellingLabel => 'Cancelling…';

  @override
  String get batchStatusQueued => 'Queued';

  @override
  String get batchStatusProcessing => 'Processing…';

  @override
  String get batchStatusSuccess => 'Read';

  @override
  String batchStatusSuccessWithStore(String store) {
    return '$store receipt read';
  }

  @override
  String get batchStatusError => 'Couldn\'t be read';

  @override
  String get batchStatusLimitSkipped => 'Limit reached, not processed';

  @override
  String get batchStatusCancelled => 'Cancelled';

  @override
  String get batchSkipButton => 'Skip';

  @override
  String batchLimitInfoMessage(int processed, int skipped) {
    return '$processed documents processed, $skipped hit the limit';
  }

  @override
  String batchSummarySnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items added to your vault',
      one: '$count item added to your vault',
    );
    return '$_temp0';
  }

  @override
  String batchSummaryWithErrorsSnackbar(int count, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items added to your vault',
      one: '$count item added to your vault',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed documents couldn\'t be read',
      one: '$failed document couldn\'t be read',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get emptyVaultTitle => 'Your vault is empty';

  @override
  String get emptyVaultSubtitle =>
      'Tap the + button below to add your first product.';

  @override
  String inboxPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count email invoices awaiting review',
      one: '$count email invoice awaiting review',
    );
    return '$_temp0';
  }

  @override
  String failedInboxCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count emails couldn\'t be read',
      one: '$count email couldn\'t be read',
    );
    return '$_temp0';
  }

  @override
  String get failedInboxDialogTitle => 'Unreadable emails';

  @override
  String get inboxFailedReasonNoAttachment => 'No receipt in the attachment';

  @override
  String get inboxFailedReasonParseFailed => 'Couldn\'t read the document';

  @override
  String get clearAction => 'Clear';

  @override
  String get closeAction => 'Close';

  @override
  String get failedInboxCleared => 'Records cleared';

  @override
  String warrantyEndingSoon(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products\' warranties end within $days days',
      one: '$count product\'s warranty ends within $days days',
    );
    return '$_temp0';
  }

  @override
  String planLimitBanner(int count, int limit) {
    return '$count/$limit products in your vault — go unlimited with Pro';
  }

  @override
  String get upcomingWarrantiesLabel => 'UPCOMING WARRANTIES';

  @override
  String allProductsLabel(int count) {
    return 'ALL PRODUCTS · $count';
  }

  @override
  String get allProductsLabelBase => 'ALL PRODUCTS';

  @override
  String get vaultSearchTooltip => 'Search';

  @override
  String get vaultSearchPlaceholder => 'Search product, store, or brand';

  @override
  String get vaultFilterAllChip => 'All';

  @override
  String get vaultCategoryLabel => 'CATEGORY';

  @override
  String get vaultWarrantyStatusLabel => 'WARRANTY STATUS';

  @override
  String get vaultWarrantyStatusUpcoming => 'Upcoming';

  @override
  String get vaultWarrantyStatusExpired => 'Expired';

  @override
  String get vaultWarrantyStatusActive => 'Active';

  @override
  String get vaultSearchEmptyTitle => 'No results found';

  @override
  String get vaultSearchEmptySubtitle =>
      'Try a different search term or clear the filters.';

  @override
  String daysRemainingChip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0';
  }

  @override
  String get warrantyRingDaySuffix => 'd';

  @override
  String get warrantyRingDaysLeftCaption => 'DAYS LEFT';

  @override
  String heroProductCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products',
      one: '$count product',
    );
    return '$_temp0';
  }

  @override
  String get heroValueCaption => 'Vault value';

  @override
  String heroSummaryLine(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products',
      one: '$count product',
    );
    return '$_temp0 · next expiry in $days days';
  }

  @override
  String heroTotalValueLabel(String amount) {
    return 'Total value $amount';
  }

  @override
  String heroFreeQuotaChip(int count, int limit) {
    return '$count/$limit products';
  }

  @override
  String heroFreeQuotaTooltip(int limit) {
    return 'The free plan holds up to $limit products — go Pro for unlimited';
  }

  @override
  String get vaultAllSafeTitle => 'All your warranties are safe';

  @override
  String vaultAllSafeSubtitle(String date) {
    return 'Next expiry: $date';
  }

  @override
  String get detailsSectionLabel => 'DETAILS';

  @override
  String get googleConnected => 'Connected to your Google account';

  @override
  String get appleConnected => 'Connected to your Apple account';

  @override
  String connectFailed(String error) {
    return 'Couldn\'t connect: $error';
  }

  @override
  String get accountInUseTitle => 'This Google account is already in use';

  @override
  String accountInUseBody(int count) {
    return 'This Google account is already linked to another vault. If you switch to it, you\'ll lose access to the $count products in this device\'s guest vault.';
  }

  @override
  String get appleAccountInUseTitle => 'This Apple account is already in use';

  @override
  String appleAccountInUseBody(int count) {
    return 'This Apple account is already linked to another vault. If you switch to it, you\'ll lose access to the $count products in this device\'s guest vault.';
  }

  @override
  String get switchToExistingAccount => 'Switch to my existing vault';

  @override
  String switchFailed(String error) {
    return 'Couldn\'t switch accounts: $error';
  }

  @override
  String signOutFailed(String error) {
    return 'Couldn\'t sign out: $error';
  }

  @override
  String get signedOutConfirmation => 'Signed out';

  @override
  String get signOut => 'Sign out';

  @override
  String get guestUserTitle => 'Guest user';

  @override
  String get unknownUser => 'User';

  @override
  String get guestVaultSubtitle => 'Your vault is stored only on this device';

  @override
  String get muhurProTitle => 'Mühür Pro';

  @override
  String get emailIngestTitle => 'Add by email';

  @override
  String get connectGoogleForEmailSubtitle =>
      'Connect with Google first for a permanent email address';

  @override
  String get emailAddressPermanentNote =>
      'This address is tied to your account — it won\'t change';

  @override
  String get copiedSnackbar => 'Copied';

  @override
  String get backupVaultTitle => 'Back up your vault';

  @override
  String get backupVaultBody =>
      'Connect your Google account and your vault stays safe even if you change phones.';

  @override
  String get connectWithGoogle => 'Connect with Google';

  @override
  String get connectWithApple => 'Connect with Apple';

  @override
  String get deleteAccountMenuTitle => 'Delete account';

  @override
  String get deleteAccountWarningTitleLinked => 'Delete your account';

  @override
  String get deleteAccountWarningTitleGuest => 'Delete your vault';

  @override
  String deleteAccountWarningBodyLinked(int count, String email) {
    return 'Your $count products, all their documents, and your vault linked to $email will be permanently deleted. This can\'t be undone.';
  }

  @override
  String deleteAccountWarningBodyGuest(int count) {
    return 'Your $count products, all their documents, and your entire vault will be permanently deleted. This can\'t be undone.';
  }

  @override
  String get deleteAccountWarningContinue => 'Continue';

  @override
  String get deleteAccountConfirmTitle => 'Last step';

  @override
  String get deleteAccountConfirmWord => 'DELETE';

  @override
  String deleteAccountConfirmInstruction(String word) {
    return 'Type \"$word\" in the box to confirm';
  }

  @override
  String get deleteAccountConfirmButton => 'Delete permanently';

  @override
  String get deleteAccountDeletingLabel => 'Deleting…';

  @override
  String get deleteAccountSuccessSnackbar =>
      'Your vault and all its data have been permanently deleted';

  @override
  String deleteAccountFailed(String error) {
    return 'Couldn\'t delete your account: $error';
  }

  @override
  String get retryLabel => 'Retry';

  @override
  String get deleteProductTitle => 'Delete product';

  @override
  String deleteProductBody(String name) {
    return '\"$name\" will be permanently deleted from your vault. Are you sure?';
  }

  @override
  String deleteFailed(String error) {
    return 'Couldn\'t delete: $error';
  }

  @override
  String notifPrefSaveFailed(String error) {
    return 'Couldn\'t save notification preference: $error';
  }

  @override
  String documentOpenFailed(String error) {
    return 'Couldn\'t open the document: $error';
  }

  @override
  String documentShareFailed(String error) {
    return 'Couldn\'t share: $error';
  }

  @override
  String get labelStore => 'Store';

  @override
  String get labelCategory => 'Category';

  @override
  String get labelPurchaseDate => 'Purchase date';

  @override
  String get labelAmount => 'Amount';

  @override
  String get labelWarrantyDuration => 'Warranty length';

  @override
  String monthsSuffix(int months) {
    return '$months months';
  }

  @override
  String get labelWarrantyEnd => 'Warranty ends';

  @override
  String get labelBrand => 'Brand';

  @override
  String get labelModel => 'Model';

  @override
  String get labelSerialNumber => 'Serial number';

  @override
  String get noDocumentAttached => 'No document attached to this product';

  @override
  String get pdfDocumentLabel => 'PDF document';

  @override
  String get warrantyNotificationsLabel => 'WARRANTY NOTIFICATIONS';

  @override
  String get notify60Label => '60 days before';

  @override
  String get notify30Label => '30 days before';

  @override
  String get notify7Label => '7 days before';

  @override
  String get maintenanceSectionLabel => 'PERIODIC MAINTENANCE';

  @override
  String get maintenanceOffLabel => 'Off';

  @override
  String maintenanceNextDateLabel(String date) {
    return 'Next maintenance: $date';
  }

  @override
  String get maintenanceMarkDoneButton => 'I had maintenance done today';

  @override
  String get maintenancePickDateButton => 'Pick a different date';

  @override
  String get maintenanceMarkDoneSnackbar => 'Maintenance date updated';

  @override
  String maintenanceSaveFailed(String error) {
    return 'Couldn\'t save maintenance setting: $error';
  }

  @override
  String get maintenanceNoReminders =>
      'No maintenance reminders for this product.';

  @override
  String get maintenanceAddReminderButton => 'Add reminder';

  @override
  String get maintenanceDefaultReminderName => 'Maintenance';

  @override
  String get maintenanceReminderNameLabel => 'Reminder name';

  @override
  String get maintenanceReminderNameHint =>
      'E.g. Inspection, Insurance, Filter change';

  @override
  String get maintenanceIntervalLabel => 'Interval';

  @override
  String get maintenanceReminderDeleteTooltip => 'Delete reminder';

  @override
  String get maintenanceReminderSaveButton => 'Add';

  @override
  String maintenanceReminderLimitReached(int max) {
    return 'A product can have at most $max reminders.';
  }

  @override
  String get maintenanceSuggestTitle => 'Set up maintenance reminders?';

  @override
  String get maintenanceSuggestSubtitle =>
      'Selected ones are saved with the product; you\'ll get a notification when maintenance is due.';

  @override
  String maintenanceSuggestChipLabel(String name, int months) {
    return '$name · $months mo';
  }

  @override
  String get documentViewerTitle => 'Document';

  @override
  String get receiptApprovalTitle => 'Confirm Receipt';

  @override
  String get addProductTitle => 'Add Product';

  @override
  String get fieldProductName => 'Product name *';

  @override
  String get validationProductNameRequired => 'Product name is required';

  @override
  String get hintProductName => 'E.g. MacBook Air M3';

  @override
  String get fieldStore => 'Store *';

  @override
  String get validationStoreRequired => 'Store is required';

  @override
  String get hintStore => 'E.g. Apple';

  @override
  String get fieldDate => 'Date *';

  @override
  String get fieldAmount => 'Amount (₺) *';

  @override
  String get validationAmountInvalid => 'Enter a valid amount';

  @override
  String get categoryLabel => 'CATEGORY';

  @override
  String get fieldWarrantyMonths => 'Warranty length (months)';

  @override
  String warrantyTableHelperNote(String brand, int months) {
    return '$brand\'s standard warranty: $months months';
  }

  @override
  String get validationMonthsInvalid => 'Enter a valid number of months';

  @override
  String get hintWarrantyMonths => 'E.g. 12';

  @override
  String get optionalDetailsLabel => 'Details (optional)';

  @override
  String productSaveFailed(String error) {
    return 'Couldn\'t save: $error';
  }

  @override
  String get addToVaultButton => 'Add to vault';

  @override
  String get documentPreviewLabel => 'Document preview';

  @override
  String get receiptRead => 'Receipt read ✓';

  @override
  String receiptReadByModel(String model) {
    return 'Receipt scanned — $model';
  }

  @override
  String get notAReceiptWarning =>
      'This doesn\'t look like a receipt. You can still fill in the fields manually and continue.';

  @override
  String get lowConfidenceFieldWarning =>
      '⚠ Couldn\'t read this field clearly — please check';

  @override
  String get documentMissingBanner =>
      'No document — details were extracted from the email';

  @override
  String get noWarrantyProductBanner =>
      'This document doesn\'t seem to have a product to track for warranty — you can still fill in the fields manually if you\'d like to save it';

  @override
  String get addDocumentButton => 'Add document';

  @override
  String get documentAttachedSnackbar => 'Document added';

  @override
  String documentAttachFailed(String error) {
    return 'Couldn\'t add document: $error';
  }

  @override
  String get editProductTitle => 'Edit Product';

  @override
  String get editProductTooltip => 'Edit';

  @override
  String get editProductSaveButton => 'Save';

  @override
  String get editProductFieldAmount => 'Amount *';

  @override
  String get editProductFieldCurrency => 'Currency';

  @override
  String get editProductValidationWarrantyInvalid =>
      'Enter a valid warranty length (1-600 months)';

  @override
  String get editProductSavedSnackbar => 'Product updated';

  @override
  String get scanSheetTitle => 'How should we add it?';

  @override
  String get scanSheetSubtitle =>
      'Scanning the document is fastest — AI fills the fields';

  @override
  String get scanCamera => 'Scan receipt (camera)';

  @override
  String get scanCameraSubtitle =>
      'Snap the document, the fields fill themselves';

  @override
  String get scanRecommendedBadge => 'RECOMMENDED';

  @override
  String get scanGallery => 'Choose from gallery';

  @override
  String get scanGallerySubtitle => 'Pick more than one image — batch scan';

  @override
  String get scanPdf => 'Choose PDF';

  @override
  String get scanPdfSubtitle => 'Pick more than one PDF — batch scan';

  @override
  String get scanManual => 'Add manually';

  @override
  String get scanManualSubtitle => 'No document — fill the fields yourself';

  @override
  String get savingLabel => 'Saving…';

  @override
  String get proComingSoonSnackbar =>
      'Coming soon — we\'ll let you know when Pro launches';

  @override
  String get proSignInPromptSnackbar =>
      'Sign in with Google before purchasing — so your Pro membership stays tied to your account';

  @override
  String get proSignInRequiredSnackbar =>
      'Not signed in — purchase was not started';

  @override
  String get proSubtitle => 'Remove your vault\'s limit, protect everything';

  @override
  String proFeatureUnlimited(int limit) {
    return 'Unlimited products (free plan: $limit)';
  }

  @override
  String get proFeatureUnlimitedBatchScan =>
      'Unlimited batch scanning (free plan: 5 documents at once)';

  @override
  String get proFeatureNoWatermark => 'Watermark-free Verification Card';

  @override
  String get proFeatureBackupExport => 'Export your vault (PDF/CSV)';

  @override
  String get proFeatureSpendingReport => 'Spending report by category/date';

  @override
  String get proBadgeLabel => 'PRO';

  @override
  String get proGateExportTitle => 'Export is a Pro feature';

  @override
  String get proGateExportSubtitle => 'Download your whole vault as PDF or CSV';

  @override
  String get proGateReportTitle => 'Spending report is a Pro feature';

  @override
  String get proGateReportSubtitle => 'See what you spent by category and year';

  @override
  String get proUnlockedTitle => 'Mühür Pro is active!';

  @override
  String get proUnlockedSubtitle => 'Here\'s what just unlocked in your vault:';

  @override
  String get proUnlockedContinueButton => 'Great, continue';

  @override
  String get proActiveLabel => 'Pro active';

  @override
  String proActiveExpirySubtitle(String date) {
    return 'Renews: $date';
  }

  @override
  String get proActiveNoExpirySubtitle => 'Your subscription is active';

  @override
  String get proManageSubscriptionAction => 'Manage';

  @override
  String get proActivePlanMonthly => 'Pro active — Monthly plan';

  @override
  String get proActivePlanYearly => 'Pro active — Yearly plan';

  @override
  String get proYearlyTopPlanNote =>
      'You\'re already on the top plan — nothing to upgrade';

  @override
  String get switchToYearlyButton => 'Switch to yearly';

  @override
  String get proSwitchProrationNote =>
      'Your remaining monthly time is credited to the yearly plan — you never pay twice for the same period';

  @override
  String get proSwitchToYearlySuccessSnackbar => 'Switched to the yearly plan';

  @override
  String get planMonthly => 'Monthly';

  @override
  String get planYearly => 'Yearly';

  @override
  String get upgradeToProButton => 'Upgrade to Pro';

  @override
  String get cancelAnytimeNote => 'Cancel anytime · via Google Play';

  @override
  String get cancelAnytimeNoteIos =>
      'Cancel anytime · manage in your Apple account';

  @override
  String get restorePurchasesAction => 'Restore purchases';

  @override
  String get proTermsOfUseAction => 'Terms of Use';

  @override
  String get proPrivacyPolicyAction => 'Privacy Policy';

  @override
  String get proPurchaseSuccessSnackbar => 'Mühür Pro is now active';

  @override
  String get proPurchaseErrorSnackbar =>
      'Purchase couldn\'t be completed, try again';

  @override
  String get restoreSuccessSnackbar => 'Your purchases were restored';

  @override
  String get restoreNothingFoundSnackbar => 'No purchases found to restore';

  @override
  String get notifPermissionTitle =>
      'Let us remind you before your warranty ends?';

  @override
  String get notifPermissionBody =>
      'We\'ll notify you 60, 30, and 7 days before your warranty expires. You can turn this off anytime from the \"Warranty notifications\" card on the product detail page.';

  @override
  String get notifPermissionBlockedWarning =>
      'Notification permission not granted — no reminders can be sent for this product.';

  @override
  String get notifPermissionEnableButton => 'Allow';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingTitle1 => 'Snap your receipt, we\'ll handle the rest';

  @override
  String get onboardingBody1 =>
      'Scan with the camera or gallery — one receipt or dozens at once; AI reads the product, amount, and warranty info for you.';

  @override
  String get onboardingTitle2 => 'We\'ll remind you before your warranty ends';

  @override
  String get onboardingBody2 =>
      'We notify you 60, 30, and 7 days ahead — no warranty ever slips by.';

  @override
  String get onboardingTitle3 => 'We won\'t let maintenance slip either';

  @override
  String get onboardingBody3 =>
      'From boilers to vehicle inspections, set a maintenance reminder on your own schedule — even after the warranty ends.';

  @override
  String get onboardingTitle4 => 'We\'ve got your back if something goes wrong';

  @override
  String get onboardingBody4 =>
      'Find the nearest authorized service, and generate a ready consumer-rights petition draft in one tap if you need it.';

  @override
  String get onboardingTitle5 => 'Build trust when reselling';

  @override
  String get onboardingBody5 =>
      'Share a Verification Card that proves your warranty is real when you sell the item.';

  @override
  String get onboardingTitle6 => 'Your documents, always at hand';

  @override
  String get onboardingBody6 =>
      'Every receipt in your vault opens, searches, exports, or shares in one tap.';

  @override
  String get feedbackMenuTitle => 'Send feedback';

  @override
  String get rateAppMenuTitle => 'Rate the app';

  @override
  String get feedbackScreenTitle => 'Feedback';

  @override
  String get feedbackCategoryLabel => 'CATEGORY';

  @override
  String get feedbackCategoryBug => 'Bug';

  @override
  String get feedbackCategorySuggestion => 'Suggestion';

  @override
  String get feedbackCategoryOther => 'Other';

  @override
  String get feedbackMessageLabel => 'Your message';

  @override
  String get feedbackMessageHint =>
      'Tell us what went wrong or what you\'d like...';

  @override
  String get feedbackMessageRequired => 'Please write a message';

  @override
  String get feedbackContactMeLabel => 'You may contact me by email';

  @override
  String get feedbackEmailHint => 'you@example.com';

  @override
  String get feedbackEmailRequired => 'Email address is required';

  @override
  String get feedbackSendButton => 'Send';

  @override
  String feedbackSendFailed(String error) {
    return 'Couldn\'t send: $error';
  }

  @override
  String get feedbackSentSnackbar => 'Thanks for your feedback';

  @override
  String get aiResultWrongLink => 'Was this result wrong?';

  @override
  String aiFeedbackContextMessage(String model) {
    return 'The AI result was wrong on the Confirm Receipt screen. Model: $model\n\nDetails:\n';
  }

  @override
  String get verificationCardCreateButton => 'Create Verification Card';

  @override
  String get verificationCardSheetTitle => 'Verification Card';

  @override
  String get verificationCardSheetSubtitle =>
      'Share it in a resale listing — shows the buyer invoice-based info and remaining warranty.';

  @override
  String get verificationCardShowAmountLabel => 'Show amount';

  @override
  String get verificationCardShowSerialLabel => 'Show serial number';

  @override
  String verificationCardGenerateFailed(String error) {
    return 'Couldn\'t create the card: $error';
  }

  @override
  String get verificationCardBrandTag => 'Recorded with Mühür';

  @override
  String get verificationCardRemainingWarrantyLabel => 'WARRANTY REMAINING';

  @override
  String get verificationCardWarrantyStatusLabel => 'WARRANTY STATUS';

  @override
  String get verificationCardWarrantyEnded => 'Warranty has ended';

  @override
  String get verificationCardWatermark => 'Made with Mühür';

  @override
  String verificationCardColophon(String date) {
    return 'This card was generated from the invoice in the user\'s Mühür vault. Created: $date';
  }

  @override
  String get authorizedServiceSectionLabel => 'AUTHORIZED SERVICE';

  @override
  String authorizedServicePageLabel(String brand) {
    return '$brand authorized service page';
  }

  @override
  String authorizedServiceSearchLabel(String brand) {
    return 'Search for $brand authorized service';
  }

  @override
  String get authorizedServiceOpenFailed => 'Couldn\'t open that';

  @override
  String serviceDirectoryTitle(String brand) {
    return '$brand Authorized Service';
  }

  @override
  String get serviceDirectoryOfficialSupportLabel =>
      'OFFICIAL BRAND SUPPORT CHANNELS';

  @override
  String get serviceDirectoryNoSupportLine =>
      'No registered support line for this brand.';

  @override
  String get serviceDirectoryCallButton => 'Call';

  @override
  String get serviceDirectoryWhatsappButton => 'WhatsApp';

  @override
  String get serviceDirectoryVerifyHereLabel =>
      'Verify your authorized service here';

  @override
  String serviceDirectoryFinderActionLabel(String brand, String city) {
    return '$brand authorized services — $city';
  }

  @override
  String get serviceDirectoryFinderPickCityLabel => 'Select a city';

  @override
  String get serviceDirectoryNearbyLabel => 'NEARBY SERVICES (SEARCH RESULTS)';

  @override
  String get serviceDirectoryNearbyExpandHint => 'Tap to view the list.';

  @override
  String get serviceDirectoryCityFieldPlaceholder => 'Select a city';

  @override
  String get serviceDirectoryCityPickerTitle => 'Select a city';

  @override
  String get serviceDirectorySearchCityHint => 'Search city';

  @override
  String get serviceDirectoryBackToCitiesTooltip => 'Back to cities';

  @override
  String serviceDirectoryDistrictPickerTitle(String city) {
    return '$city - select a district';
  }

  @override
  String get serviceDirectorySearchDistrictHint => 'Search district';

  @override
  String serviceDirectoryWholeCityOption(String city) {
    return 'All of $city (no district)';
  }

  @override
  String get serviceDirectorySideAnadolu => 'Asian Side';

  @override
  String get serviceDirectorySideAvrupa => 'European Side';

  @override
  String get serviceDirectoryNoDistrictResults =>
      'No district matches this search.';

  @override
  String get serviceDirectoryEmptyCityPrompt => 'Select a city to see results.';

  @override
  String get serviceDirectoryDisclaimerBanner =>
      'These results are compiled from a search engine — Mühür doesn\'t verify that these businesses are authorized services. A repair done at an unauthorized service may void your warranty — confirm authorization on the brand\'s own page.';

  @override
  String get serviceDirectoryNoResults => 'No results found in this city.';

  @override
  String get serviceDirectoryOpenMapsButton => 'Open in Maps';

  @override
  String get serviceDirectoryQuotaExceeded =>
      'Today\'s service search quota is full. Please try again later.';

  @override
  String get serviceDirectoryConfigError =>
      'This search is temporarily unavailable due to a configuration issue. Please try again later.';

  @override
  String get serviceDirectoryNetworkError =>
      'Couldn\'t load nearby services. Check your connection and try again.';

  @override
  String get serviceDirectoryLocationSortLabel => 'Sort by my location';

  @override
  String get serviceDirectoryLocationSortNeedCityHint =>
      'Select a city first to sort by distance.';

  @override
  String get serviceDirectoryLocationLoadingHint => 'Getting location…';

  @override
  String get serviceDirectoryLocationActiveHint => 'Sorted by your location.';

  @override
  String serviceDirectoryLocationDeniedHint(String place) {
    return 'Location permission denied, sorting by $place center.';
  }

  @override
  String serviceDirectoryLocationServiceDisabledHint(String place) {
    return 'Device location is off, sorting by $place center.';
  }

  @override
  String serviceDirectoryLocationDeniedForeverHint(String place) {
    return 'Location permission permanently denied, sorting by $place center.';
  }

  @override
  String get serviceDirectoryLocationUnavailableHint =>
      'No location reference found, sorting by city name instead.';

  @override
  String get serviceDirectoryLocationOpenSettingsButton => 'Allow in settings';

  @override
  String serviceDirectoryDistanceMeters(String meters) {
    return '$meters m';
  }

  @override
  String serviceDirectoryDistanceKm(String km) {
    return '$km km';
  }

  @override
  String get thhCreatePetitionButton => 'Create THH petition draft';

  @override
  String get thhAbbreviationHint =>
      'THH — Consumer Arbitration Committee (Tüketici Hakem Heyeti)';

  @override
  String get thhScreenTitle => 'THH Petition Draft';

  @override
  String get thhFaultSectionLabel => 'FAULT / COMPLAINT DESCRIPTION';

  @override
  String get thhFaultHint => 'Describe the problem you had with the product…';

  @override
  String get thhFaultRequired => 'Fault description is required';

  @override
  String get thhRemedySectionLabel => 'REQUESTED REMEDY';

  @override
  String get thhRemedyOnarim => 'Free repair';

  @override
  String get thhRemedyDegisim => 'Replacement with a flawless equivalent';

  @override
  String get thhRemedyIndirim => 'Price reduction';

  @override
  String get thhRemedyIade => 'Rescission of the contract';

  @override
  String get thhIdentitySectionLabel => 'APPLICANT INFORMATION';

  @override
  String get thhPrivacyNotice =>
      'This information never leaves your phone — it\'s only written into the petition.';

  @override
  String get thhFieldAdSoyad => 'Full name';

  @override
  String get thhFieldTckn => 'National ID number';

  @override
  String get thhFieldAdres => 'Address';

  @override
  String get thhFieldTelefon => 'Phone';

  @override
  String get thhIdentityFieldRequired => 'This field is required';

  @override
  String get thhTcknInvalid => 'National ID number must be 11 digits';

  @override
  String get thhGenerateButton => 'Create draft';

  @override
  String get thhQuotaExceeded =>
      'You can create at most 5 drafts a day. Try again tomorrow.';

  @override
  String thhProductIncomplete(String detail) {
    return 'The product record is missing information ($detail). Edit the product and try again.';
  }

  @override
  String thhGenerateFailedGeneric(String error) {
    return 'Couldn\'t create the draft: $error';
  }

  @override
  String get thhDisclaimerLabel => 'NOT LEGAL ADVICE';

  @override
  String get thhCourtWarningLabel => 'CONSUMER COURT WARNING';

  @override
  String get thhCourtWarningBody =>
      'Your dispute amount is above the THH monetary limit — your case may need to go to Consumer Court instead.';

  @override
  String get thhDraftSectionLabel => 'PETITION DRAFT';

  @override
  String get thhInfoSectionLabel => 'HOW TO APPLY';

  @override
  String get appearanceSectionLabel => 'Appearance';

  @override
  String get appearanceCardSubtitle => 'Choose the app colour theme';

  @override
  String get appearanceSystemLabel => 'System';

  @override
  String get appearanceLightLabel => 'Light';

  @override
  String get appearanceDarkLabel => 'Dark';

  @override
  String get languageSectionLabel => 'Language';

  @override
  String get languageCardSubtitle => 'Choose the app language';

  @override
  String get languageSystemLabel => 'Device language';

  @override
  String get languageTurkishLabel => 'Türkçe';

  @override
  String get languageEnglishLabel => 'English';

  @override
  String get privacyPolicyRowTitle => 'Privacy Policy';

  @override
  String get privacyPolicyRowSubtitle => 'See how your data is protected';

  @override
  String get exportVaultRowTitle => 'Export vault';

  @override
  String get exportVaultRowSubtitle => 'Share as PDF or CSV';

  @override
  String get exportFormatSheetTitle => 'How should we export it?';

  @override
  String get exportFormatCsv => 'CSV (spreadsheet)';

  @override
  String get exportFormatPdf => 'PDF (table)';

  @override
  String get exportEmptyVaultMessage =>
      'Your vault is empty — nothing to export.';

  @override
  String exportFailedSnackbar(String error) {
    return 'Couldn\'t export: $error';
  }

  @override
  String get exportColumnName => 'Name';

  @override
  String get exportColumnCategory => 'Category';

  @override
  String get exportColumnStore => 'Store';

  @override
  String get exportColumnPurchaseDate => 'Purchase Date';

  @override
  String get exportColumnAmount => 'Amount';

  @override
  String get exportColumnWarrantyEnd => 'Warranty End';

  @override
  String get exportPdfTitle => 'Muhur - Vault Export';

  @override
  String exportPdfGeneratedAt(String date) {
    return 'Generated: $date';
  }

  @override
  String get spendingReportRowTitle => 'Spending report';

  @override
  String get spendingReportRowSubtitle => 'Summary by category and year';

  @override
  String get spendingReportTitle => 'Spending Report';

  @override
  String get spendingYearAll => 'All';

  @override
  String get spendingTotalLabel => 'Total';

  @override
  String spendingItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return '$_temp0';
  }

  @override
  String get spendingEmptyState => 'No products in this period.';

  @override
  String get exitConfirmMessage => 'Press back again to exit';
}
