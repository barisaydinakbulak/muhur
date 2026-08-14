import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/models/parsed_receipt.dart';

/// `parseReceipt` callable'ının döneceğe benzer bir örnek yanıt — platform
/// kanalından geldiği gibi `Map<Object?, Object?>` ile simüle edilir.
Map<Object?, Object?> _sampleResponse({String documentType = 'invoice'}) {
  return {
    'document_type': documentType,
    'store': 'Apple Türkiye',
    'product': {
      'name': 'MacBook Air M3',
      'brand': 'Apple',
      'model': 'MacBook Air',
      'serial_number': 'SN-123',
    },
    'purchase_date': '2026-03-10',
    'total_amount': 54999.9,
    'currency': 'TRY',
    'warranty_months': 24,
    'category': 'electronics',
    'other_items': [
      {'name': 'USB-C kablo', 'amount': 199.0},
    ],
    'confidence': {
      'store': 0.95,
      'product_name': 0.9,
      'purchase_date': 0.8,
      'total_amount': 0.99,
    },
    'model': 'claude-haiku-4-5',
  };
}

void main() {
  group('ParsedReceipt.fromMap', () {
    test('tüm alanları doğru şekilde ayrıştırır', () {
      final result = ParsedReceipt.fromMap(
        Map<String, dynamic>.from(_sampleResponse()),
      );

      expect(result.documentType, ReceiptDocumentType.invoice);
      expect(result.store, 'Apple Türkiye');
      expect(result.product.name, 'MacBook Air M3');
      expect(result.product.brand, 'Apple');
      expect(result.product.model, 'MacBook Air');
      expect(result.product.serialNumber, 'SN-123');
      expect(result.purchaseDate, DateTime(2026, 3, 10));
      expect(result.totalAmount, 54999.9);
      expect(result.currency, 'TRY');
      expect(result.warrantyMonths, 24);
      expect(result.category, 'electronics');
      expect(result.otherItems, hasLength(1));
      expect(result.otherItems.single.name, 'USB-C kablo');
      expect(result.otherItems.single.amount, 199.0);
      expect(result.confidence.store, 0.95);
      expect(result.confidence.productName, 0.9);
      expect(result.confidence.purchaseDate, 0.8);
      expect(result.confidence.totalAmount, 0.99);
      expect(result.model, 'claude-haiku-4-5');
    });

    test('document_type değerlerini doğru enum\'a eşler', () {
      expect(
        ParsedReceipt.fromMap(
          Map<String, dynamic>.from(_sampleResponse(documentType: 'receipt')),
        ).documentType,
        ReceiptDocumentType.receipt,
      );
      expect(
        ParsedReceipt.fromMap(
          Map<String, dynamic>.from(_sampleResponse(documentType: 'e_invoice')),
        ).documentType,
        ReceiptDocumentType.eInvoice,
      );
      expect(
        ParsedReceipt.fromMap(
          Map<String, dynamic>.from(
            _sampleResponse(documentType: 'not_a_receipt'),
          ),
        ).documentType,
        ReceiptDocumentType.notAReceipt,
      );
    });

    test('null alanlar güvenle işlenir', () {
      final map = {
        'document_type': 'not_a_receipt',
        'store': null,
        'product': {
          'name': null,
          'brand': null,
          'model': null,
          'serial_number': null,
        },
        'purchase_date': null,
        'total_amount': null,
        'currency': null,
        'warranty_months': null,
        'category': 'other',
        'other_items': <Object?>[],
        'confidence': {
          'store': 0,
          'product_name': 0,
          'purchase_date': 0,
          'total_amount': 0,
        },
        'model': 'claude-sonnet-5',
      };

      final result = ParsedReceipt.fromMap(Map<String, dynamic>.from(map));

      expect(result.store, isNull);
      expect(result.product.name, isNull);
      expect(result.purchaseDate, isNull);
      expect(result.totalAmount, isNull);
      expect(result.warrantyMonths, isNull);
      expect(result.otherItems, isEmpty);
      expect(result.confidence.store, 0);
    });

    test(
      'platform kanalından gelen iç içe Map<Object?, Object?> ile çalışır',
      () {
        // Callable sonucu bazen dış Map string keyli, iç map'ler Object? keyli
        // gelebilir — _asStringMap bunu normalize etmeli.
        final Map<Object?, Object?> nested = {
          'name': 'iPhone 15',
          'brand': 'Apple',
          'model': null,
          'serial_number': null,
        };
        final map = <String, dynamic>{
          'document_type': 'invoice',
          'store': 'Teknosa',
          'product': nested,
          'purchase_date': '2026-01-05',
          'total_amount': 100,
          'currency': 'TRY',
          'warranty_months': 12,
          'category': 'electronics',
          'other_items': <Object?>[],
          'confidence': <Object?, Object?>{
            'store': 0.7,
            'product_name': 0.7,
            'purchase_date': 0.7,
            'total_amount': 0.7,
          },
          'model': 'claude-haiku-4-5',
        };

        final result = ParsedReceipt.fromMap(map);

        expect(result.product.name, 'iPhone 15');
        expect(result.product.brand, 'Apple');
        expect(result.totalAmount, 100.0);
      },
    );
  });
}
