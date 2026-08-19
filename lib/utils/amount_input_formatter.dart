import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Tutar alanının biçimi Türkçe kalıptır: binlik ayracı `.`, ondalık ayracı
/// `,` (ör. `18.499,90`). Ekranlarda ham `NumberFormat` kurmak yerine bu
/// dosyadaki yardımcılar kullanılır — yazarken uygulanan biçim ile kaydederken
/// yapılan ayrıştırma (`parseAmount`) TEK yerden gelsin, ikisi ayrışmasın.
///
/// Uygulama dili İngilizceye alındığında da kalıp TR kalır: alanın ayrıştırma
/// mantığı (`.` at, `,` → `.`) baştan beri TR'ye göre yazılmış, para
/// gösterimini locale'e göre değiştirmek ayrı bir karar (ve migration)
/// gerektirir — burada bilinçli olarak sabitlendi.
final NumberFormat _groupFormat = NumberFormat('#,##0', 'tr');
final NumberFormat _displayFormat = NumberFormat('#,##0.00', 'tr');

/// Kullanıcının gördüğü metni (`18.499,90`) sayıya çevirir. Boş/geçersiz
/// girdide `null` döner — çağıran taraf doğrulamayı kendi yapar.
double? parseAmount(String raw) {
  final normalized = raw.trim().replaceAll('.', '').replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  return double.tryParse(normalized);
}

/// Sayıyı alanın beklediği biçime çevirir (`18499.9` → `18.499,90`).
/// AI'nin okuduğu tutar alana bu şekilde yazılır.
String formatAmountForField(double amount) => _displayFormat.format(amount);

/// Yalnız rakamlardan oluşan tam sayı kısmını binlik ayraçla gruplar.
/// Boş girdide boş string döner (alan "0" ile ÖN DOLU gelmemeli).
String groupAmountDigits(String digits) {
  final onlyDigits = digits.replaceAll(RegExp(r'[^0-9]'), '');
  if (onlyDigits.isEmpty) return '';
  // 15 haneden uzun girdi `int.parse` taşmasına gitmesin — tutar alanında
  // anlamlı bir üst sınır ve kullanıcı yazarken sessizce kırpılır.
  final capped = onlyDigits.length > 15
      ? onlyDigits.substring(0, 15)
      : onlyDigits;
  final stripped = capped.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  return _groupFormat.format(int.parse(stripped));
}

/// Tutar alanı için canlı biçimlendirici: yazarken binlik ayracı ekler,
/// ondalık kısmı en fazla 2 haneye indirir ve imleci kullanıcının bulunduğu
/// rakamda tutar.
///
/// Kurallar:
/// - `.` bir GRUPLAMA işaretidir, kullanıcı girdisinden temizlenir; ayracı
///   biçimlendirici kendisi koyar.
/// - Kullanıcı ondalık ayracı olarak `.` tuşuna basarsa (bazı klavyelerde
///   `,` yok) ve metinde henüz `,` yoksa, basılan tuş `,`'ya çevrilir —
///   aksi halde `18499.90` sessizce `1849990`'a dönüşürdü (100 kat hata).
/// - Alan boşsa boş kalır: "0" ön dolu GELMEZ.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text;
    var cursor = newValue.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) cursor = text.length;

    // Tek karakter EKLENDİYSE ve eklenen karakter `.` ise (ve henüz ondalık
    // ayracı yoksa) bunu ondalık ayracı say — bkz. sınıf dokümanı.
    if (text.length == oldValue.text.length + 1 &&
        !text.contains(',') &&
        cursor > 0 &&
        cursor <= text.length &&
        text[cursor - 1] == '.') {
      text = '${text.substring(0, cursor - 1)},${text.substring(cursor)}';
    }

    // Rakamlar + İLK virgül dışındaki her şey atılır; imlecin önündeki
    // "anlamlı karakter" sayısı imleci geri koymak için sayılır.
    final buffer = StringBuffer();
    var seenComma = false;
    var keptBeforeCursor = 0;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      final isDigit = ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39;
      if (isDigit) {
        buffer.write(ch);
        if (i < cursor) keptBeforeCursor++;
      } else if (ch == ',' && !seenComma) {
        seenComma = true;
        buffer.write(ch);
        if (i < cursor) keptBeforeCursor++;
      }
    }

    final cleaned = buffer.toString();
    if (cleaned.isEmpty) {
      return const TextEditingValue(text: '');
    }

    final commaIndex = cleaned.indexOf(',');
    final String formatted;
    if (commaIndex < 0) {
      formatted = groupAmountDigits(cleaned);
    } else {
      var decimals = cleaned.substring(commaIndex + 1);
      if (decimals.length > 2) decimals = decimals.substring(0, 2);
      final integerPart = groupAmountDigits(cleaned.substring(0, commaIndex));
      formatted = '${integerPart.isEmpty ? '0' : integerPart},$decimals';
    }

    // İmleç: biçimli metinde soldan sayarak `keptBeforeCursor` kadar
    // rakam/virgül geçtikten sonraki konuma yerleşir.
    var offset = formatted.length;
    var counted = 0;
    for (var i = 0; i < formatted.length; i++) {
      if (formatted[i] != '.') counted++;
      if (counted >= keptBeforeCursor) {
        offset = i + 1;
        break;
      }
    }
    if (keptBeforeCursor == 0) offset = 0;

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: offset.clamp(0, formatted.length),
      ),
    );
  }
}
