import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/l10n/generated/app_localizations_en.dart';
import 'package:muhur/l10n/generated/app_localizations_tr.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/services/vault_export_service.dart';

Product _product({
  String id = 'p1',
  String name = 'Buzdolabı',
  String categoryId = 'appliance',
  String store = 'Mağaza',
  double amountValue = 1000,
  String amountCurrency = 'TRY',
}) {
  final purchase = DateTime(2026, 1, 15);
  return Product(
    id: id,
    name: name,
    store: store,
    categoryId: categoryId,
    purchaseDate: purchase,
    amountValue: amountValue,
    amountCurrency: amountCurrency,
    warrantyMonths: 24,
    createdAt: purchase,
    updatedAt: purchase,
  );
}

void main() {
  // `buildVaultPdf` gömülü yazı tipini `rootBundle.load` ile okuyor —
  // bare `test()` altında bu, ServicesBinding kurulmadığı için
  // "Binding has not yet been initialized" ile fırlar. `flutter_test`in
  // asıl bağlamayı (varlık paketi dahil) kurması için tek satır yeter;
  // `pdf_thumbnail_test.dart`daki `testWidgets` kaçınma gerekçesi (pdfx'in
  // platform kanalı) burada geçerli DEĞİL — TTF ayrıştırma saf Dart.
  TestWidgetsFlutterBinding.ensureInitialized();

  final AppLocalizations trL10n = AppLocalizationsTr();
  final AppLocalizations enL10n = AppLocalizationsEn();

  group('gömülü PDF yazı tipi (assets/fonts/NotoSans-*.ttf)', () {
    // Uygulamanın PDF'e basabileceği TÜM karakterleri (Türkçe aksanlar +
    // formatProductAmount'ın kullandığı tüm para birimi sembolleri) burada
    // sabitliyoruz: font dosyası ileride yanlışlıkla değişirse (ör. yanlış
    // varyant/alt küme) bu test önce kırılsın, sessiz boş kutuya düşmesin.
    const gerekliKarakterler =
        'şŞğĞıİçÇöÖüÜ' // Türkçe'ye özgü + tam Latin aksan seti
        '₺\$€£¥₽'; // formatProductAmount sembolleri

    Future<TtfParser> loadFont(String asset) async {
      final data = await rootBundle.load(asset);
      return TtfParser(data);
    }

    test('Regular ağırlık gerekli tüm karakterlerin glifini içerir', () async {
      final font = await loadFont('assets/fonts/NotoSans-Regular.ttf');
      for (final char in gerekliKarakterler.runes) {
        expect(
          font.charToGlyphIndexMap.containsKey(char),
          isTrue,
          reason:
              'U+${char.toRadixString(16)} (${String.fromCharCode(char)}) '
              'NotoSans-Regular.ttf içinde YOK',
        );
      }
    });

    test('Bold ağırlık gerekli tüm karakterlerin glifini içerir', () async {
      final font = await loadFont('assets/fonts/NotoSans-Bold.ttf');
      for (final char in gerekliKarakterler.runes) {
        expect(
          font.charToGlyphIndexMap.containsKey(char),
          isTrue,
          reason:
              'U+${char.toRadixString(16)} (${String.fromCharCode(char)}) '
              'NotoSans-Bold.ttf içinde YOK',
        );
      }
    });
  });

  group('buildVaultCsv', () {
    test('başlık satırı + ürün satırlarını doğru sütunlarla üretir', () {
      final products = [
        _product(id: 'p1', name: 'Buzdolabı', categoryId: 'appliance'),
      ];
      final csv = buildVaultCsv(products, trL10n);
      final lines = const LineSplitter().convert(csv.trim());

      expect(
        lines[0],
        'Ad,Kategori,Mağaza,Satın Alma Tarihi,Tutar,Garanti Bitiş',
      );
      expect(lines[1], contains('Buzdolabı'));
      expect(lines[1], contains('Beyaz Eşya'));
      expect(lines[1], contains('15.01.2026'));
      // Garanti bitişi: 15.01.2026 + 24 ay = 15.01.2028.
      expect(lines[1], contains('15.01.2028'));
    });

    test('virgül/tırnak içeren alanları RFC 4180 biçiminde kaçışlar', () {
      final products = [
        _product(name: 'Ürün, "Özel" Baskı', store: 'A, B Mağazası'),
      ];
      final csv = buildVaultCsv(products, trL10n);
      final lines = const LineSplitter().convert(csv.trim());

      expect(lines[1], contains('"Ürün, ""Özel"" Baskı"'));
      expect(lines[1], contains('"A, B Mağazası"'));
    });

    test('Türkçe karakterleri kayıpsız korur (CSV düz UTF-8 metindir)', () {
      final products = [_product(name: 'Şarj Ünitesi ğüşıöç')];
      final csv = buildVaultCsv(products, trL10n);
      expect(csv, contains('Şarj Ünitesi ğüşıöç'));
    });

    test('EN locale ile kategori adı İngilizce basılır', () {
      final products = [_product(categoryId: 'appliance')];
      final csv = buildVaultCsv(products, enL10n);
      expect(csv, contains('Appliance'));
      expect(csv, isNot(contains('Beyaz Eşya')));
    });

    test('boş kasa yalnız başlık satırını üretir', () {
      final csv = buildVaultCsv(const [], trL10n);
      final lines = const LineSplitter().convert(csv.trim());
      expect(lines, hasLength(1));
    });
  });

  group('buildVaultPdf', () {
    test(
      'geçerli bir PDF üretir (magic bytes + boyut) ve Unicode fırlatmaz',
      () async {
        final products = [
          _product(name: 'Şarj Cihazı ğıİÖ'),
          _product(id: 'p2', name: 'Klima', categoryId: 'appliance'),
        ];
        final bytes = await buildVaultPdf(products, trL10n);

        expect(bytes, isA<Uint8List>());
        expect(bytes.length, greaterThan(100));
        // PDF dosyaları "%PDF-" ile başlar.
        expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
      },
    );

    test(
      'tam Türkçe aksan seti + tüm para birimi sembolleriyle fırlatmadan '
      'üretir (gömülü fonttan ÖNCE bunlar pdfSafeText ile sadeleştiriliyordu)',
      () async {
        final products = [
          for (final currency in ['TRY', 'USD', 'EUR', 'GBP', 'JPY', 'RUB'])
            _product(
              id: currency,
              name: 'Şarj Ünitesi ğüşıöçĞÜŞİÖÇ — $currency',
              amountCurrency: currency,
            ),
        ];
        final bytes = await buildVaultPdf(products, trL10n);
        expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
        expect(bytes.length, greaterThan(100));
      },
    );

    test('boş kasa için de hata fırlatmadan bir PDF üretir', () async {
      final bytes = await buildVaultPdf(const [], trL10n);
      expect(bytes.length, greaterThan(0));
    });
  });

  group('VaultExportService.export — orkestrasyon (yazım/paylaşım sahte)', () {
    test(
      'CSV: doğru dosya adı + UTF-8 bayt içeriğiyle yazıp paylaşır',
      () async {
        final calls = <String>[];
        String? writtenName;
        Uint8List? writtenBytes;
        String? sharedPath;

        final service = VaultExportService(
          fileWriter: (bytes, name) async {
            calls.add('write');
            writtenName = name;
            writtenBytes = bytes;
            return '/fake/tmp/$name';
          },
          sharer: (path) async {
            calls.add('share');
            sharedPath = path;
          },
        );

        final products = [_product()];
        await service.export(products, trL10n, format: VaultExportFormat.csv);

        expect(calls, ['write', 'share']);
        expect(writtenName, 'muhur-kasa.csv');
        expect(utf8.decode(writtenBytes!), contains('Buzdolabı'));
        expect(sharedPath, '/fake/tmp/muhur-kasa.csv');
      },
    );

    test('PDF: doğru dosya adıyla yazıp paylaşır', () async {
      final calls = <String>[];
      String? writtenName;

      final service = VaultExportService(
        fileWriter: (bytes, name) async {
          calls.add('write');
          writtenName = name;
          return '/fake/tmp/$name';
        },
        sharer: (path) async {
          calls.add('share');
        },
      );

      await service.export([_product()], trL10n, format: VaultExportFormat.pdf);

      expect(calls, ['write', 'share']);
      expect(writtenName, 'muhur-kasa.pdf');
    });
  });
}
