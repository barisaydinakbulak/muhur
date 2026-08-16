import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/parsed_receipt.dart';
import 'receipt_intake_controller.dart';

/// Kuyruktaki tek bir belgenin o anki durumu.
enum BatchScanItemStatus {
  /// Henüz sırası gelmedi.
  queued,

  /// Şu an yükleniyor/ayrıştırılıyor.
  processing,

  /// Yüklendi + ayrıştırıldı, onay bekliyor.
  success,

  /// Yükleme/ayrıştırma hata verdi.
  error,

  /// Kuyruk başlarken hesaplanan kalan hak yetmediği için hiç işlenmedi.
  limitSkipped,

  /// Kullanıcı iptal ettiği için sırası gelmeden bırakıldı.
  cancelled,
}

/// Kuyruğa alınan tek bir kaynak dosya — kamera/galeri/PDF seçicisinden ya
/// da bir "Paylaş" olayından gelir.
class BatchScanInput {
  final File file;
  final String mimeType;

  /// Yerelde okunan ham belge baytları (görsel JPEG/PNG ya da PDF) — AI Onay
  /// ekranındaki [_AiPreviewCard]'a doğrudan taşınır. Kamera/galeri/PDF
  /// seçim ve paylaşım akışlarının hepsi doldurur; dosya okunamazsa `null`
  /// kalır (akış durdurulmaz — önizleme yalnız fallback ikona düşer).
  final Uint8List? documentBytes;

  /// İlerleme panelinde gösterilecek kısa ad — verilmezse dosya yolunun son
  /// bölümü kullanılır.
  final String displayName;

  BatchScanInput({
    required this.file,
    required this.mimeType,
    this.documentBytes,
    String? displayName,
  }) : displayName = displayName ?? _fileNameFrom(file.path);

  static String _fileNameFrom(String path) {
    final slash = path.lastIndexOf('/');
    return slash == -1 ? path : path.substring(slash + 1);
  }
}

/// Kuyruktaki bir belgenin canlı durumu — [BatchScanQueueController]
/// tarafından yerinde güncellenir (mutable), UI [ChangeNotifier] ile
/// yeniden çizilir.
class BatchScanItem {
  final BatchScanInput input;
  BatchScanItemStatus status;
  ParsedReceipt? result;
  String? storagePath;
  Object? error;

  BatchScanItem(this.input) : status = BatchScanItemStatus.queued;
}

/// Seçilen birden fazla belgeyi TEK TEK (paralel DEĞİL) yükleyip ayrıştıran
/// kuyruk denetleyicisi.
///
/// [ReceiptIntakeController] enjekte edilir — gerçek Storage/Functions
/// çağrısı bu sınıfta hiç yapılmaz; testte sahte uploader/parser ile
/// sıra/iptal/limit/hata senaryoları bağımsız doğrulanabilir.
///
/// Ücretsiz katman limiti kuyruk BAŞLARKEN bir kez hesaplanır ([allowance]):
/// yalnız ilk [allowance] kadar dosya işlenir (yüklenir+ayrıştırılır) —
/// kalanlar hiç ağa gönderilmeden [BatchScanItemStatus.limitSkipped] olarak
/// işaretlenir (gereksiz API maliyeti yaratmasın diye).
class BatchScanQueueController extends ChangeNotifier {
  final List<BatchScanItem> items;
  final ReceiptIntakeController intakeController;
  final String uid;
  final int allowance;

  bool _cancelRequested = false;
  bool _running = false;
  bool _done = false;
  int _currentIndex = -1;

  BatchScanQueueController({
    required List<BatchScanInput> inputs,
    required this.intakeController,
    required this.uid,
    required this.allowance,
  }) : items = [for (final input in inputs) BatchScanItem(input)];

  bool get isRunning => _running;
  bool get isDone => _done;
  bool get isCancelled => _cancelRequested;
  int get total => items.length;

  /// Şu an işlenmekte olan (ya da son işlenenin) 0 tabanlı indeksi.
  int get currentIndex => _currentIndex;

  int get successCount =>
      items.where((i) => i.status == BatchScanItemStatus.success).length;
  int get errorCount =>
      items.where((i) => i.status == BatchScanItemStatus.error).length;
  int get limitSkippedCount =>
      items.where((i) => i.status == BatchScanItemStatus.limitSkipped).length;

  /// Başarıyla işlenmiş belgeler — art arda onay akışına bunlar verilir.
  List<BatchScanItem> get successfulItems =>
      items.where((i) => i.status == BatchScanItemStatus.success).toList();

  /// Kalan (henüz sırası gelmemiş) dosyaları durdurur — sırası gelmiş/bitmiş
  /// olanlar dokunulmadan kuyrukta kalır.
  void cancel() {
    if (_done || _cancelRequested) return;
    _cancelRequested = true;
    notifyListeners();
  }

  /// Kuyruğu sırayla işler. Yalnız bir kez çağrılabilir.
  Future<void> run() async {
    if (_running || _done) return;
    _running = true;
    for (var i = 0; i < items.length; i++) {
      if (_cancelRequested) {
        for (var j = i; j < items.length; j++) {
          items[j].status = BatchScanItemStatus.cancelled;
        }
        break;
      }
      final item = items[i];
      if (i >= allowance) {
        item.status = BatchScanItemStatus.limitSkipped;
        notifyListeners();
        continue;
      }
      _currentIndex = i;
      item.status = BatchScanItemStatus.processing;
      notifyListeners();
      try {
        final intake = await intakeController.processAndUpload(
          uid: uid,
          file: item.input.file,
          mimeType: item.input.mimeType,
        );
        item.result = intake.result;
        item.storagePath = intake.storagePath;
        item.status = BatchScanItemStatus.success;
      } catch (e) {
        item.error = e;
        item.status = BatchScanItemStatus.error;
      }
      notifyListeners();
    }
    _running = false;
    _done = true;
    notifyListeners();
  }
}
