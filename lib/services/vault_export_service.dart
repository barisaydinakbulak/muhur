import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../utils/money.dart';

/// Kasa dışa aktarma biçimi.
enum VaultExportFormat { csv, pdf }

/// [buildVaultPdf]'te gömülü yazı tipi olarak kullanılan Noto Sans TTF'leri
/// `rootBundle`'dan bir kez okuyup önbelleğe alır. Noto Sans, `pdf`
/// paketinin varsayılan temel yazı tipinin (Helvetica/WinAnsi) aksine
/// Türkçeye özgü ş/ğ/ı/İ/ç/ö/ü ve ₺ işaretini kapsar — bkz.
/// `assets/fonts/OFL.txt` (SIL Open Font License 1.1, ticari kullanım ve
/// yeniden dağıtım serbest).
class _VaultPdfFonts {
  static pw.Font? _regular;
  static pw.Font? _bold;

  static Future<(pw.Font, pw.Font)> load() async {
    final regular = _regular ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'),
    );
    final bold = _bold ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'),
    );
    return (regular, bold);
  }
}

/// Tek bir CSV alanını RFC 4180'e yakın biçimde kaçışlar: alan virgül,
/// tırnak ya da satır sonu içeriyorsa çift tırnak içine alınır, alan
/// içindeki her `"` `""`'ye ikilenir.
String _csvField(String value) {
  final needsQuoting =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  final escaped = value.replaceAll('"', '""');
  return needsQuoting ? '"$escaped"' : escaped;
}

/// [products]'ı `ad, kategori, mağaza, satın alma tarihi, tutar, garanti
/// bitiş tarihi` sütunlu bir CSV'ye elle dönüştürür — harici paket YOK.
/// UTF-8 düz metin olduğu için Türkçe karakterler hiç kayıpsız çıkar.
String buildVaultCsv(List<Product> products, AppLocalizations l10n) {
  final languageCode = l10n.localeName;
  final dateFormat = DateFormat('dd.MM.yyyy');
  final buffer = StringBuffer();

  final headers = [
    l10n.exportColumnName,
    l10n.exportColumnCategory,
    l10n.exportColumnStore,
    l10n.exportColumnPurchaseDate,
    l10n.exportColumnAmount,
    l10n.exportColumnWarrantyEnd,
  ];
  buffer.writeln(headers.map(_csvField).join(','));

  for (final product in products) {
    final category = categoryByKey(product.categoryId);
    final categoryName = languageCode == 'tr'
        ? category.nameTr
        : category.nameEn;
    final row = [
      product.name,
      categoryName,
      product.store,
      dateFormat.format(product.purchaseDate),
      formatProductAmount(product.amountValue, product.amountCurrency),
      dateFormat.format(product.warrantyEndDate),
    ];
    buffer.writeln(row.map(_csvField).join(','));
  }

  return buffer.toString();
}

/// [products]'ı basit, okunabilir bir tablo olarak PDF'e basar (ad,
/// kategori, tutar, garanti bitişi). Görsel şölen hedeflenmez — tek amaç
/// yedek/paylaşım için doğru ve okunaklı bir döküm. Gömülü Noto Sans yazı
/// tipi sayesinde Türkçe karakterler ve ₺ sembolü sadeleştirilmeden,
/// [formatProductAmount]'ın ürettiği biçimle aynen basılır — bkz.
/// [_VaultPdfFonts].
Future<Uint8List> buildVaultPdf(
  List<Product> products,
  AppLocalizations l10n,
) async {
  final languageCode = l10n.localeName;
  final dateFormat = DateFormat('dd.MM.yyyy');
  final (regularFont, boldFont) = await _VaultPdfFonts.load();
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
  );

  final headers = [
    l10n.exportColumnName,
    l10n.exportColumnCategory,
    l10n.exportColumnAmount,
    l10n.exportColumnWarrantyEnd,
  ];

  final data = [
    for (final product in products)
      [
        product.name,
        languageCode == 'tr'
            ? categoryByKey(product.categoryId).nameTr
            : categoryByKey(product.categoryId).nameEn,
        formatProductAmount(product.amountValue, product.amountCurrency),
        dateFormat.format(product.warrantyEndDate),
      ],
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (context) => [
        pw.Text(
          l10n.exportPdfTitle,
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          l10n.exportPdfGeneratedAt(dateFormat.format(DateTime.now())),
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 16),
        pw.TableHelper.fromTextArray(
          headers: headers,
          data: data,
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 10,
          ),
          cellStyle: const pw.TextStyle(fontSize: 9.5),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.centerRight,
            3: pw.Alignment.centerRight,
          },
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        ),
      ],
    ),
  );

  return doc.save();
}

/// Baytları paylaşılabilir bir dosyaya yazıp yolunu döner. Gerçek uygulama
/// [writeVaultExportToTempFile] — `Directory.systemTemp`, path_provider YOK
/// (aynı desen: `verification_card_service.dart`).
typedef VaultExportFileWriter =
    Future<String> Function(Uint8List bytes, String fileName);

/// "Paylaş" adımı — varsayılan [SharePlus.instance.share].
typedef VaultExportSharer = Future<void> Function(String filePath);

Future<String> writeVaultExportToTempFile(
  Uint8List bytes,
  String fileName,
) async {
  final file = File('${Directory.systemTemp.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// Kasadaki ürünleri CSV/PDF olarak üretip cihazın paylaşım sayfasından
/// paylaşan servis. Üretim (bayt üretimi) ve G/Ç/paylaşım adımları AYRI
/// enjekte edilebilir — `verification_card_service.dart` ile aynı desen,
/// testler gerçek dosya sistemine/platform kanalına dokunmadan orkestrasyonu
/// doğrulayabilir.
class VaultExportService {
  final VaultExportFileWriter _writeFile;
  final VaultExportSharer _share;

  VaultExportService({
    VaultExportFileWriter? fileWriter,
    VaultExportSharer? sharer,
  }) : _writeFile = fileWriter ?? writeVaultExportToTempFile,
       _share = sharer ?? _defaultShare;

  static Future<void> _defaultShare(String filePath) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(filePath)]));
  }

  /// [format]'a göre baytları üretir, geçici dosyaya yazar ve paylaşım
  /// sayfasını açar.
  Future<void> export(
    List<Product> products,
    AppLocalizations l10n, {
    required VaultExportFormat format,
  }) async {
    final Uint8List bytes;
    final String fileName;
    switch (format) {
      case VaultExportFormat.csv:
        bytes = Uint8List.fromList(utf8.encode(buildVaultCsv(products, l10n)));
        fileName = 'muhur-kasa.csv';
        break;
      case VaultExportFormat.pdf:
        bytes = await buildVaultPdf(products, l10n);
        fileName = 'muhur-kasa.pdf';
        break;
    }
    final path = await _writeFile(bytes, fileName);
    await _share(path);
  }
}
