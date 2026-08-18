import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/services/document_picker.dart';
import 'package:muhur/services/pdf_thumbnail.dart';
import 'package:muhur/services/receipt_document_service.dart';
import 'package:muhur/services/receipt_uploader.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

class _DocumentUpdate {
  final String id;
  final String storagePath;
  final String mimeType;

  const _DocumentUpdate({
    required this.id,
    required this.storagePath,
    required this.mimeType,
  });
}

class _MaintenanceUpdate {
  final String id;
  final int? maintenanceIntervalMonths;
  final DateTime? lastMaintenanceAt;

  const _MaintenanceUpdate({
    required this.id,
    required this.maintenanceIntervalMonths,
    required this.lastMaintenanceAt,
  });
}

class _FakeRepository implements ProductRepository {
  final List<String> deleted = [];
  final List<NotificationPrefs> prefsUpdates = [];
  final List<_DocumentUpdate> documentUpdates = [];
  final List<_MaintenanceUpdate> maintenanceUpdates = [];
  Object? errorToThrow;
  Object? prefsErrorToThrow;
  Object? documentErrorToThrow;
  Object? maintenanceErrorToThrow;

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {
    if (errorToThrow != null) throw errorToThrow!;
    deleted.add(id);
  }

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {
    if (prefsErrorToThrow != null) throw prefsErrorToThrow!;
    prefsUpdates.add(prefs);
  }

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {
    if (documentErrorToThrow != null) throw documentErrorToThrow!;
    documentUpdates.add(
      _DocumentUpdate(id: id, storagePath: storagePath, mimeType: mimeType),
    );
  }

  @override
  Future<void> updateMaintenance(
    String id, {
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {
    if (maintenanceErrorToThrow != null) throw maintenanceErrorToThrow!;
    maintenanceUpdates.add(
      _MaintenanceUpdate(
        id: id,
        maintenanceIntervalMonths: maintenanceIntervalMonths,
        lastMaintenanceAt: lastMaintenanceAt,
      ),
    );
  }

  final List<Product> updatedProducts = [];
  Object? updateErrorToThrow;

  @override
  Future<void> updateProduct(Product product) async {
    if (updateErrorToThrow != null) throw updateErrorToThrow!;
    updatedProducts.add(product);
  }
}

class _FakeDocumentService implements ReceiptDocumentService {
  Uint8List? previewBytes;
  File? downloadResult;
  final List<String> downloadCalls = [];

  @override
  Future<Uint8List?> loadPreviewBytes(String storagePath) async {
    return previewBytes;
  }

  @override
  Future<File> downloadToLocalFile(String storagePath, String fileName) async {
    downloadCalls.add(storagePath);
    final result = downloadResult;
    if (result == null) {
      throw StateError('downloadResult ayarlanmadı');
    }
    return result;
  }
}

/// [PdfxFirstPageRenderer] YERİNE testte enjekte edilir — gerçek pdfx'in
/// native platform kanalı widget testinde kayıtlı DEĞİLDİR ve çağrı hata
/// fırlatmak yerine SONSUZA DEK ASILI kalabilir (bkz. product_detail_screen
/// .dart'taki `_pdfThumbnail` uyarı yorumu). Bu yüzden `previewBytes` set
/// edilen HER PDF testinde mutlaka bu sahte enjekte edilmeli.
class _FakePdfRenderer implements PdfFirstPageRenderer {
  _FakePdfRenderer({this.result});

  final Uint8List? result;
  int callCount = 0;

  @override
  Future<Uint8List?> renderFirstPage(
    Uint8List pdfBytes, {
    int targetWidth = 480,
  }) async {
    callCount++;
    return result;
  }
}

class _FakeReceiptUploader implements ReceiptUploader {
  final String returnPath;
  final Object? errorToThrow;
  final List<String> uploadedForUid = [];

  _FakeReceiptUploader({required this.returnPath, this.errorToThrow});

  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    uploadedForUid.add(uid);
    return returnPath;
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {}
}

class _FakeDocumentPicker implements DocumentPicker {
  final PickedDocument? result;

  _FakeDocumentPicker(this.result);

  @override
  Future<PickedDocument?> pickDocument() async => result;
}

Product _product() {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    brand: 'Apple',
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets('Ürün bilgileri gösterilir, belge yoksa nötr mesaj gösterilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: _product(),
          repository: _FakeRepository(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('iPhone 15'), findsWidgets);
    expect(find.text('Apple'), findsWidgets);
    expect(find.textContaining('₺46.999'), findsOneWidget);
    expect(find.text('Bu ürüne bağlı bir belge yok'), findsOneWidget);
    expect(find.text('Belge ekle'), findsOneWidget);
    // Belge yoksa Storage'a hiç dokunulmamalı — Aç/Paylaş butonları da yok.
    expect(find.text('Paylaş'), findsNothing);
  });

  testWidgets('uid verilmezse "Belge ekle" butonu pasif gösterilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: _product(),
          repository: _FakeRepository(),
        ),
      ),
    );
    await tester.pump();

    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Belge ekle'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'Belge ekle: seçilen belge yüklenir, repository güncellenir, kart '
    'anında yenilenir',
    (tester) async {
      // "Yetkili servis" satırı eklendiğinden liste uzadı (bkz. bu
      // dosyadaki "Bildirim toggle'ları" testinin aynı nedenle kullandığı
      // Size(400, 1400)) — varsayılan (800x600) görüntü alanında "Belge
      // ekle" düğmesi ekran dışına taşıp tap() hit-test uyarısı veriyordu.
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tempFile = File(
        '${Directory.systemTemp.path}/muhur-attach-test.pdf',
      )..writeAsBytesSync([1, 2, 3]);
      addTearDown(() {
        if (tempFile.existsSync()) tempFile.deleteSync();
      });

      final repository = _FakeRepository();
      final uploader = _FakeReceiptUploader(
        returnPath: 'users/u1/receipts/new-doc.pdf',
      );
      final picker = _FakeDocumentPicker(
        PickedDocument(file: tempFile, mimeType: 'application/pdf'),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: _product(),
            repository: repository,
            uid: 'u1',
            receiptUploader: uploader,
            documentPicker: picker,
            documentService: _FakeDocumentService(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Belge ekle'));
      await tester.pumpAndSettle();

      expect(uploader.uploadedForUid, ['u1']);
      expect(repository.documentUpdates, hasLength(1));
      expect(repository.documentUpdates.single.id, 'p1');
      expect(
        repository.documentUpdates.single.storagePath,
        'users/u1/receipts/new-doc.pdf',
      );
      expect(repository.documentUpdates.single.mimeType, 'application/pdf');
      expect(find.text('Belge eklendi'), findsOneWidget);
      // Kart anında yenilendi: artık PDF belgesi gösteriliyor, "Belge yok"
      // mesajı ve butonu kayboldu.
      expect(find.text('PDF belge'), findsOneWidget);
      expect(find.text('Bu ürüne bağlı bir belge yok'), findsNothing);
    },
  );

  testWidgets('Belge ekle: yükleme hata verirse SnackBar gösterilir', (
    tester,
  ) async {
    // "Yetkili servis" satırı eklendiğinden liste uzadı — bkz. bu
    // dosyadaki diğer "Belge ekle" testindeki aynı gerekçe.
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tempFile = File(
      '${Directory.systemTemp.path}/muhur-attach-error-test.pdf',
    )..writeAsBytesSync([1, 2, 3]);
    addTearDown(() {
      if (tempFile.existsSync()) tempFile.deleteSync();
    });

    final repository = _FakeRepository();
    final uploader = _FakeReceiptUploader(
      returnPath: 'users/u1/receipts/new-doc.pdf',
      errorToThrow: Exception('ağ hatası'),
    );
    final picker = _FakeDocumentPicker(
      PickedDocument(file: tempFile, mimeType: 'application/pdf'),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: _product(),
          repository: repository,
          uid: 'u1',
          receiptUploader: uploader,
          documentPicker: picker,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Belge ekle'));
    await tester.pumpAndSettle();

    expect(repository.documentUpdates, isEmpty);
    expect(find.textContaining('Belge eklenemedi'), findsOneWidget);
  });

  testWidgets('Bildirim toggle\'ları varsayılan olarak açık gösterilir', (
    tester,
  ) async {
    // "Doğrulama Kartı oluştur" düğmesi eklendiğinden liste uzadı — bildirim
    // tercihleri artık varsayılan (800x600) test görüntü alanı + önbellek
    // payının dışında kalabiliyor (bkz. bu dosyadaki diğer testlerin aynı
    // nedenle kullandığı Size(400, 1400)).
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: _product(),
          repository: _FakeRepository(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('60 gün kala'), findsOneWidget);
    expect(find.text('30 gün kala'), findsOneWidget);
    expect(find.text('7 gün kala'), findsOneWidget);
    final switches = tester.widgetList<Switch>(find.byType(Switch));
    expect(switches.every((s) => s.value == true), isTrue);
  });

  testWidgets(
    'Bir toggle kapatılınca repository.updateNotificationPrefs çağrılır',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeRepository();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: _product(),
            repository: repository,
          ),
        ),
      );
      await tester.pump();

      // "60 gün kala" satırındaki Switch'i kapat.
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(repository.prefsUpdates, hasLength(1));
      expect(repository.prefsUpdates.single.notify60, isFalse);
      expect(repository.prefsUpdates.single.notify30, isTrue);
      expect(repository.prefsUpdates.single.notify7, isTrue);
    },
  );

  testWidgets(
    'updateNotificationPrefs hata verirse toggle eski haline döner ve SnackBar gösterilir',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeRepository()
        ..prefsErrorToThrow = Exception('ağ hatası');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: _product(),
            repository: repository,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Bildirim tercihi kaydedilemedi'),
        findsOneWidget,
      );
      final switches = tester.widgetList<Switch>(find.byType(Switch));
      expect(switches.first.value, isTrue); // Geri alındı.
    },
  );

  testWidgets('Görüntü belgesi satır içi önizlemeyle gösterilir', (
    tester,
  ) async {
    // Gerçek bir kod çözücünün tanıyabileceği geçerli bir 4x4 PNG üret.
    final tinyImage = img.Image(width: 4, height: 4);
    img.fill(tinyImage, color: img.ColorRgb8(120, 30, 30));
    final bytes = Uint8List.fromList(img.encodePng(tinyImage));
    final service = _FakeDocumentService()..previewBytes = bytes;
    final product = _product().copyWith(
      receiptStoragePath: 'users/u1/receipts/x.jpg',
      receiptMimeType: 'image/jpeg',
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: product,
          repository: _FakeRepository(),
          documentService: service,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(); // FutureBuilder'ın tamamlanmasını bekle.

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Aç'), findsNothing); // Görüntüde "Aç" gerekmiyor.
    expect(find.text('Paylaş'), findsOneWidget);
  });

  testWidgets('PDF belgesi için Aç butonu belgeyi indirir ve açar', (
    tester,
  ) async {
    // "Yetkili servis" satırı eklendiğinden liste uzadı — bkz. bu
    // dosyadaki diğer "Belge ekle" testindeki aynı gerekçe.
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final localFile = File('${Directory.systemTemp.path}/fake-receipt.pdf');
    final service = _FakeDocumentService()..downloadResult = localFile;
    String? openedPath;
    final product = _product().copyWith(
      receiptStoragePath: 'users/u1/receipts/x.pdf',
      receiptMimeType: 'application/pdf',
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: product,
          repository: _FakeRepository(),
          documentService: service,
          openFile: (path) async {
            openedPath = path;
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.text('PDF belge'), findsOneWidget);
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, ['users/u1/receipts/x.pdf']);
    expect(openedPath, localFile.path);
  });

  testWidgets(
    'Paylaş butonu belgeyi indirir ve paylaşım callback\'ini çağırır',
    (tester) async {
      // "Yetkili servis" satırı eklendiğinden liste uzadı — bkz. bu
      // dosyadaki diğer "Belge ekle" testindeki aynı gerekçe.
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final localFile = File('${Directory.systemTemp.path}/fake-receipt.pdf');
      final service = _FakeDocumentService()..downloadResult = localFile;
      String? sharedPath;
      String? sharedLabel;
      final product = _product().copyWith(
        receiptStoragePath: 'users/u1/receipts/x.pdf',
        receiptMimeType: 'application/pdf',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: product,
            repository: _FakeRepository(),
            documentService: service,
            shareFile: (path, label) async {
              sharedPath = path;
              sharedLabel = label;
            },
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Paylaş'));
      await tester.pumpAndSettle();

      expect(sharedPath, localFile.path);
      expect(sharedLabel, product.name);
    },
  );

  testWidgets('Belge açma hata verirse SnackBar gösterilir', (tester) async {
    // "Yetkili servis" satırı eklendiğinden liste uzadı — bkz. bu
    // dosyadaki diğer "Belge ekle" testindeki aynı gerekçe.
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeDocumentService(); // downloadResult null -> hata
    final product = _product().copyWith(
      receiptStoragePath: 'users/u1/receipts/x.pdf',
      receiptMimeType: 'application/pdf',
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: product,
          repository: _FakeRepository(),
          documentService: service,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Belge açılamadı'), findsOneWidget);
  });

  testWidgets('Sil, onay diyaloğu olmadan silmez', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(product: _product(), repository: repository),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Sil'));
    await tester.pump();

    expect(find.text('Ürünü sil'), findsOneWidget);
    expect(repository.deleted, isEmpty);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isEmpty);
  });

  testWidgets('Sil onaylanınca repository.deleteProduct çağrılır', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(product: _product(), repository: repository),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Sil'));
    await tester.pump();
    await tester.tap(find.text('Sil').last);
    await tester.pumpAndSettle();

    expect(repository.deleted, ['p1']);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: ProductDetailScreen(
              product: _product(),
              repository: _FakeRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('iPhone 15'), findsWidgets);
    },
  );

  testWidgets(
    'PDF belgeli üründe 360dp/1.3x/koyu temada taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final product = _product().copyWith(
        receiptStoragePath: 'users/u1/receipts/x.pdf',
        receiptMimeType: 'application/pdf',
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: ProductDetailScreen(
              product: product,
              repository: _FakeRepository(),
              documentService: _FakeDocumentService(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('PDF belge'), findsOneWidget);
    },
  );

  testWidgets(
    'PDF belgesi render edilebilirse ilk sayfa görsel önizleme olarak '
    'gösterilir ve dokununca mevcut "Aç" akışı tetiklenir',
    (tester) async {
      // "Yetkili servis" satırı eklendiğinden liste uzadı — bkz. bu
      // dosyadaki diğer "Belge ekle" testindeki aynı gerekçe.
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tinyImage = img.Image(width: 4, height: 4);
      img.fill(tinyImage, color: img.ColorRgb8(40, 90, 200));
      final thumbnailBytes = Uint8List.fromList(img.encodePng(tinyImage));

      final localFile = File('${Directory.systemTemp.path}/fake-receipt.pdf');
      final service = _FakeDocumentService()
        ..previewBytes = Uint8List.fromList([1, 2, 3])
        ..downloadResult = localFile;
      final renderer = _FakePdfRenderer(result: thumbnailBytes);
      String? openedPath;
      final product = _product().copyWith(
        receiptStoragePath: 'users/u1/receipts/x.pdf',
        receiptMimeType: 'application/pdf',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: product,
            repository: _FakeRepository(),
            documentService: service,
            pdfRenderer: renderer,
            openFile: (path) async {
              openedPath = path;
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(); // FutureBuilder'ın tamamlanmasını bekle.

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('PDF belge'), findsNothing);
      expect(renderer.callCount, 1);

      await tester.tap(find.byType(Image));
      await tester.pumpAndSettle();

      expect(service.downloadCalls, ['users/u1/receipts/x.pdf']);
      expect(openedPath, localFile.path);
    },
  );

  testWidgets(
    'PDF render başarısız olursa (pdfRenderer null döner) önceki ikon+etiket '
    'satırı korunur',
    (tester) async {
      final service = _FakeDocumentService()
        ..previewBytes = Uint8List.fromList([1, 2, 3]);
      final renderer = _FakePdfRenderer(result: null);
      final product = _product().copyWith(
        receiptStoragePath: 'users/u1/receipts/x.pdf',
        receiptMimeType: 'application/pdf',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.dark,
          home: ProductDetailScreen(
            product: product,
            repository: _FakeRepository(),
            documentService: service,
            pdfRenderer: renderer,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(Image), findsNothing);
      expect(find.text('PDF belge'), findsOneWidget);
    },
  );

  // --- Periyodik bakım ---------------------------------------------------
  //
  // Sabit purchaseDate kullanan ayrı bir fixture: _product()'ın purchaseDate'i
  // DateTime.now() olduğundan "Sıradaki bakım: dd.MM.yyyy" metnini
  // deterministik biçimde doğrulayabilmek için burada sabit bir tarih gerekir.
  Product maintenanceProduct({
    int? intervalMonths,
    DateTime? lastMaintenanceAt,
  }) {
    final now = DateTime.now();
    return Product(
      id: 'p1',
      name: 'Kombi',
      brand: 'Vaillant',
      store: 'Yetkili Bayi',
      categoryId: 'appliance',
      purchaseDate: DateTime(2026, 1, 10),
      amountValue: 25000,
      warrantyMonths: 24,
      maintenanceIntervalMonths: intervalMonths,
      lastMaintenanceAt: lastMaintenanceAt,
      createdAt: now,
      updatedAt: now,
    );
  }

  testWidgets(
    'Bakım kapalıyken "Kapalı" çipi seçili gösterilir, sıradaki tarih/eylem '
    'yok — eski (alan içermeyen) ürünlerle aynı davranış',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: maintenanceProduct(),
            repository: _FakeRepository(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('PERİYODİK BAKIM'), findsOneWidget);
      expect(find.text('Kapalı'), findsOneWidget);
      expect(find.text('6 ay'), findsOneWidget);
      expect(find.text('12 ay'), findsOneWidget);
      expect(find.text('24 ay'), findsOneWidget);
      expect(find.textContaining('Sıradaki bakım'), findsNothing);
      expect(find.text('Bakımı bugün yaptırdım'), findsNothing);
    },
  );

  testWidgets(
    'Aralık çipi seçilince repository.updateMaintenance çağrılır ve sıradaki '
    'bakım tarihi + eylem butonu belirir',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeRepository();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: maintenanceProduct(),
            repository: repository,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('12 ay'));
      await tester.pumpAndSettle();

      expect(repository.maintenanceUpdates, hasLength(1));
      expect(repository.maintenanceUpdates.single.id, 'p1');
      expect(
        repository.maintenanceUpdates.single.maintenanceIntervalMonths,
        12,
      );
      expect(repository.maintenanceUpdates.single.lastMaintenanceAt, isNull);
      // purchaseDate 10.01.2026 + 12 ay (hiç bakım yapılmadı, taban
      // purchaseDate) = 10.01.2027.
      expect(find.text('Sıradaki bakım: 10.01.2027'), findsOneWidget);
      expect(find.text('Bakımı bugün yaptırdım'), findsOneWidget);
    },
  );

  testWidgets('"Bakımı bugün yaptırdım": lastMaintenanceAt bugüne çekilir, '
      'onay SnackBar\'ı gösterilir', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: maintenanceProduct(intervalMonths: 6),
          repository: repository,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Bakımı bugün yaptırdım'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    expect(repository.maintenanceUpdates, hasLength(1));
    expect(repository.maintenanceUpdates.single.maintenanceIntervalMonths, 6);
    expect(repository.maintenanceUpdates.single.lastMaintenanceAt, today);
    expect(find.text('Bakım tarihi güncellendi'), findsOneWidget);
  });

  testWidgets('"Farklı tarih seç": geçmiş bir tarih elle seçilebilir, bugüne '
      'ZORLANMAZ — sıradaki bakım seçilen tarih baz alınarak hesaplanır', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProductDetailScreen(
          // lastMaintenanceAt sabit -> showDatePicker'ın initialDate'i
          // (dolayısıyla açılan takvim ayı) deterministik: Mart 2026.
          product: maintenanceProduct(
            intervalMonths: 6,
            lastMaintenanceAt: DateTime(2026, 3, 10),
          ),
          repository: repository,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Farklı tarih seç'));
    await tester.pumpAndSettle();

    // Takvim Mart 2026'yı gösteriyor (initialDate 10.03.2026) — 5'ine
    // dokunup bugünden ÖNCEKİ bir tarihi seçiyoruz.
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();

    expect(repository.maintenanceUpdates, hasLength(1));
    expect(repository.maintenanceUpdates.single.maintenanceIntervalMonths, 6);
    expect(
      repository.maintenanceUpdates.single.lastMaintenanceAt,
      DateTime(2026, 3, 5),
    );
    expect(find.text('Bakım tarihi güncellendi'), findsOneWidget);
    // purchaseDate DEĞİL, seçilen tarih (05.03.2026) + 6 ay baz alınıyor.
    expect(find.text('Sıradaki bakım: 05.09.2026'), findsOneWidget);
  });

  testWidgets(
    'updateMaintenance hata verirse seçim eski haline döner ve SnackBar '
    'gösterilir',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeRepository()
        ..maintenanceErrorToThrow = Exception('ağ hatası');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: maintenanceProduct(),
            repository: repository,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('12 ay'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bakım ayarı kaydedilemedi'), findsOneWidget);
      // Geri alındı: hâlâ "Kapalı" seçili, sıradaki tarih/eylem yok.
      expect(find.textContaining('Sıradaki bakım'), findsNothing);
      expect(find.text('Bakımı bugün yaptırdım'), findsNothing);
    },
  );

  testWidgets(
    'Bakım AÇIKKEN 360dp genişlikte, 1.3x textScaler ve koyu temada taşma '
    'olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 900),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: ProductDetailScreen(
              product: maintenanceProduct(
                intervalMonths: 24,
                lastMaintenanceAt: DateTime(2026, 1, 10),
              ),
              repository: _FakeRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);

      // Kart, kısa viewport'ta ListView'ın tembel inşa ettiği alanın altında
      // kalabilir (henüz bulunamaz) — bakım kartına kadar kaydırıp orada da
      // taşma/istisna olmadığını doğrula.
      await tester.scrollUntilVisible(
        find.text('Bakımı bugün yaptırdım'),
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Bakımı bugün yaptırdım'), findsOneWidget);
    },
  );
}
