import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

/// [text] içindeki Türkçeye özgü aksanlı harfleri sadeleştirir (ş→s, ğ→g,
/// ı→i, İ→I, Ş→S, Ğ→G). YALNIZ [buildPdf] çıktısı için kullanılır: `pdf`
/// paketinin gömülü temel yazı tipi (Helvetica/WinAnsi kodlaması) bu
/// harfleri İÇERMEZ — basılmadan boş kutu çıkardı. Repoda Türkçeyi eksiksiz
/// kapsayan (OFL/Apache gibi dağıtılabilir lisanslı) gömülü bir yazı tipi
/// YOK; böyle bir font eklemek ayrı bir karar (lisans + paket boyutu) —
/// bilinçli bir uzlaşma: okunabilirlik, eksiksiz aksandan önce gelir. [ç],
/// [ö], [ü] Latin-1/WinAnsi kapsamında old. için DOKUNULMAZ. CSV bu sorunu
/// hiç YAŞAMAZ (düz UTF-8 metin, harf kaybı yok) — bkz. [buildCsv].
String pdfSafeText(String text) {
  const replacements = {
    'ş': 's',
    'Ş': 'S',
    'ğ': 'g',
    'Ğ': 'G',
    'ı': 'i',
    'İ': 'I',
    // Em/en dash ve düz olmayan tırnaklar da gömülü temel yazı tipinin
    // (Helvetica) `pdf` paketindeki kodlama tablosunda YOK — boş kutuya
    // düşmesinler diye ASCII karşılıklarına indirgenir. Bu, uygulamanın
    // KENDİ ürettiği metinlerde (ör. PDF başlığı) görülen karakterleri
    // kapsar; kullanıcının ürün adına yazdığı KEYFİ Unicode (emoji, CJK,
    // başka dillerin aksanları) için garanti YOK — bkz. dosya başı notu.
    '—': '-',
    '–': '-',
    '’': "'",
    '‘': "'",
    '“': '"',
    '”': '"',
    '…': '...',
  };
  var result = text;
  replacements.forEach((from, to) {
    result = result.replaceAll(from, to);
  });
  return result;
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

/// [formatProductAmount]'ın ürettiği bazı para birimi SEMBOLLERİ (₺ Türk
/// Lirası, ₽ Ruble) `pdf` paketinin gömülü temel yazı tipinde YOK — boş
/// kutuya düşerdi. PDF'te bu yüzden [formatProductAmount] KULLANILMAZ:
/// tutar her zaman `formatProductAmount`ın "bilinmeyen kod" dalıyla aynı
/// biçimde — sayı + ISO kodu ("1.250 TRY") — basılır. Sembol yerine kod
/// göstermek, hangi para birimi olursa olsun tek tip ve GARANTİ okunaklı
/// (tamamı ASCII); CSV bu sorunu yaşamaz, orada gerçek sembol kalır (bkz.
/// [buildVaultCsv]).
String _pdfSafeAmount(double value, String currency) {
  final kod = currency.trim().toUpperCase();
  final sayi = NumberFormat.decimalPattern('tr_TR').format(value);
  return '$sayi $kod';
}

/// [products]'ı basit, okunabilir bir tablo olarak PDF'e basar (ad,
/// kategori, tutar, garanti bitişi). Görsel şölen hedeflenmez — tek amaç
/// yedek/paylaşım için doğru ve okunaklı bir döküm. Türkçe aksan kaybı için
/// bkz. [pdfSafeText] üstündeki not, tutar biçimi için bkz. [_pdfSafeAmount].
Future<Uint8List> buildVaultPdf(
  List<Product> products,
  AppLocalizations l10n,
) async {
  final languageCode = l10n.localeName;
  final dateFormat = DateFormat('dd.MM.yyyy');
  final doc = pw.Document();

  final headers = [
    l10n.exportColumnName,
    l10n.exportColumnCategory,
    l10n.exportColumnAmount,
    l10n.exportColumnWarrantyEnd,
  ].map(pdfSafeText).toList();

  final data = [
    for (final product in products)
      [
        pdfSafeText(product.name),
        pdfSafeText(
          languageCode == 'tr'
              ? categoryByKey(product.categoryId).nameTr
              : categoryByKey(product.categoryId).nameEn,
        ),
        _pdfSafeAmount(product.amountValue, product.amountCurrency),
        dateFormat.format(product.warrantyEndDate),
      ],
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (context) => [
        pw.Text(
          pdfSafeText(l10n.exportPdfTitle),
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          pdfSafeText(
            l10n.exportPdfGeneratedAt(dateFormat.format(DateTime.now())),
          ),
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
