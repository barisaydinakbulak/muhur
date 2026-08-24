import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/product.dart';
import '../services/review_service.dart';
import '../services/thh_petition_service.dart';
import '../theme/app_theme.dart';

/// Ürün detayındaki "THH dilekçe taslağı oluştur" düğmesinden açılır. Kendi
/// [Scaffold]'u vardır — push edilen ekranlarda Material atası eksikse tema
/// gelmez.
///
/// Tek ekran, İKİ adım: form (arıza + seçimlik hak + kimlik) -> sonuç
/// (feragatname + taslak metni + eylemler). Adımlar ayrı bir Route DEĞİL,
/// [_result] alanının null olup olmamasına göre AYNI [Scaffold] içinde
/// değişir — kimlik alanları kullanıcının az önce girdiği haliyle sonuç
/// adımına (yer tutucu doldurma) hemen aktarılabilsin diye.
///
/// GİZLİLİK (İHLAL EDİLEMEZ): [_adSoyadController]/[_tcknController]/
/// [_adresController]/[_telefonController] hiçbir zaman [_service]'e
/// gönderilmez ve cihazda kalıcı olarak SAKLANMAZ (yalnız bu State
/// nesnesinin ömrü boyunca, form durumu olarak tutulur). Sunucuya giden tek
/// çağrı [ThhPetitionService.generatePetition] — imzasında kimlik alanı hiç
/// YOK (bkz. thh_petition_service.dart dosya başı yorumu).
class ThhPetitionScreen extends StatefulWidget {
  final Product product;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Functions
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final ThhPetitionService? service;

  /// Sonuç ekranındaki "Paylaş" davranışı — varsayılan
  /// `SharePlus.instance.share` ile DÜZ METİN paylaşımı (PDF şimdilik YOK).
  /// Testte sahte enjekte edilebilir.
  final Future<void> Function(String text)? shareText;

  const ThhPetitionScreen({
    super.key,
    required this.product,
    this.service,
    this.shareText,
  });

  @override
  State<ThhPetitionScreen> createState() => _ThhPetitionScreenState();
}

class _ThhPetitionScreenState extends State<ThhPetitionScreen> {
  late final ThhPetitionService _service =
      widget.service ?? CloudFunctionsThhPetitionService();

  late final Future<void> Function(String text) _shareText =
      widget.shareText ?? _defaultShareText;

  final _faultController = TextEditingController();
  final _adSoyadController = TextEditingController();
  final _tcknController = TextEditingController();
  final _adresController = TextEditingController();
  final _telefonController = TextEditingController();

  ThhRemedy _remedy = ThhRemedy.onarim;
  bool _submitting = false;

  String? _faultError;
  String? _adSoyadError;
  String? _tcknError;
  String? _adresError;
  String? _telefonError;
  String? _submitError;

  // Sonuç adımı — null iken form gösterilir.
  ThhPetitionResult? _result;
  String? _filledPetitionText;

  @override
  void dispose() {
    _faultController.dispose();
    _adSoyadController.dispose();
    _tcknController.dispose();
    _adresController.dispose();
    _telefonController.dispose();
    super.dispose();
  }

  static Future<void> _defaultShareText(String text) async {
    await SharePlus.instance.share(ShareParams(text: text));
  }

  static bool _isValidTckn(String value) => RegExp(r'^\d{11}$').hasMatch(value);

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final fault = _faultController.text.trim();
    final adSoyad = _adSoyadController.text.trim();
    final tckn = _tcknController.text.trim();
    final adres = _adresController.text.trim();
    final telefon = _telefonController.text.trim();

    setState(() {
      _faultError = fault.isEmpty ? l10n.thhFaultRequired : null;
      _adSoyadError = adSoyad.isEmpty ? l10n.thhIdentityFieldRequired : null;
      _tcknError = _isValidTckn(tckn) ? null : l10n.thhTcknInvalid;
      _adresError = adres.isEmpty ? l10n.thhIdentityFieldRequired : null;
      _telefonError = telefon.isEmpty ? l10n.thhIdentityFieldRequired : null;
      _submitError = null;
    });
    if (_faultError != null ||
        _adSoyadError != null ||
        _tcknError != null ||
        _adresError != null ||
        _telefonError != null) {
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await _service.generatePetition(
        productId: widget.product.id,
        faultDescription: fault,
        remedy: _remedy,
      );
      if (!mounted) return;
      // Yalnız değer-anı damgası — bu ekranda diyalog KESİNLİKLE tetiklenmez
      // (kullanıcı arızalı ürün stresinde, bkz. ReviewService dokümanı).
      unawaited(ReviewService.recordPetitionGenerated());
      setState(() {
        _submitting = false;
        _result = result;
        _filledPetitionText = fillThhPetitionPlaceholders(
          result.dilekceMetni,
          adSoyad: adSoyad,
          tckn: tckn,
          adres: adres,
          telefon: telefon,
        );
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = _mapError(l10n, e);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = l10n.thhGenerateFailedGeneric('$e');
      });
    }
  }

  /// Sunucudan gelen `HttpsError.code`'u anlaşılır Türkçe metne çevirir.
  /// `resource-exhausted`/`failed-precondition` DIŞINDAKİ tüm kodlar (ağ
  /// hatası, `unauthenticated`, `internal`, vb.) aynı genel mesaja düşer —
  /// ekran her durumda bir "Tekrar dene" eylemi sunar (bkz. [_submit]'in
  /// tekrar çağrılabilir olması).
  String _mapError(AppLocalizations l10n, FirebaseFunctionsException e) {
    switch (e.code) {
      case 'resource-exhausted':
        return l10n.thhQuotaExceeded;
      case 'failed-precondition':
        return l10n.thhProductIncomplete(e.message ?? '');
      default:
        return l10n.thhGenerateFailedGeneric(e.message ?? e.code);
    }
  }

  Future<void> _copy() async {
    final text = _filledPetitionText;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).copiedSnackbar)),
    );
  }

  Future<void> _share() async {
    final text = _filledPetitionText;
    if (text == null) return;
    await _shareText(text);
  }

  String _remedyLabel(AppLocalizations l10n, ThhRemedy remedy) {
    return switch (remedy) {
      ThhRemedy.onarim => l10n.thhRemedyOnarim,
      ThhRemedy.degisim => l10n.thhRemedyDegisim,
      ThhRemedy.indirim => l10n.thhRemedyIndirim,
      ThhRemedy.iade => l10n.thhRemedyIade,
    };
  }

  TextStyle _sectionLabelStyle(MuhurColors colors) => TextStyle(
    color: colors.sectionLabel,
    fontSize: 11,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.8,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);
    final result = _result;
    final filledText = _filledPetitionText;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.thhScreenTitle)),
      body: SafeArea(
        child: result != null && filledText != null
            ? _buildResult(context, l10n, colors, result, filledText)
            : _buildForm(context, l10n, colors),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: result != null && filledText != null
            ? _buildResultActions(l10n)
            : _buildSubmitButton(l10n),
      ),
    );
  }

  Widget _buildSubmitButton(AppLocalizations l10n) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _submitting ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: _submitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Text(
                l10n.thhGenerateButton,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
      ),
    );
  }

  Widget _buildResultActions(AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _copy,
            icon: const Icon(Icons.copy_outlined, size: 16),
            label: Text(l10n.copyTooltip),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _share,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.share_outlined, size: 16),
            label: Text(l10n.shareLabel),
          ),
        ),
      ],
    );
  }

  Widget _buildForm(
    BuildContext context,
    AppLocalizations l10n,
    MuhurColors colors,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      children: [
        Text(l10n.thhFaultSectionLabel, style: _sectionLabelStyle(colors)),
        const SizedBox(height: 10),
        TextField(
          controller: _faultController,
          minLines: 4,
          maxLines: 8,
          maxLength: 2000,
          decoration: InputDecoration(
            hintText: l10n.thhFaultHint,
            errorText: _faultError,
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.thhRemedySectionLabel, style: _sectionLabelStyle(colors)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final remedy in ThhRemedy.values)
              _ThhRemedyChip(
                label: _remedyLabel(l10n, remedy),
                selected: _remedy == remedy,
                colors: colors,
                onTap: () => setState(() => _remedy = remedy),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Text(l10n.thhIdentitySectionLabel, style: _sectionLabelStyle(colors)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.iconBoxBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline, size: 16, color: colors.sectionLabel),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.thhPrivacyNotice,
                  style: TextStyle(color: colors.sectionLabel, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _adSoyadController,
          decoration: InputDecoration(
            labelText: l10n.thhFieldAdSoyad,
            errorText: _adSoyadError,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tcknController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 11,
          decoration: InputDecoration(
            labelText: l10n.thhFieldTckn,
            errorText: _tcknError,
          ),
        ),
        TextField(
          controller: _adresController,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: l10n.thhFieldAdres,
            errorText: _adresError,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _telefonController,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: l10n.thhFieldTelefon,
            errorText: _telefonError,
          ),
        ),
        if (_submitError != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.warningBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _submitError!,
                  style: TextStyle(
                    color: colors.warningText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(l10n.retryLabel),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResult(
    BuildContext context,
    AppLocalizations l10n,
    MuhurColors colors,
    ThhPetitionResult result,
    String filledText,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      children: [
        _ThhNoticeBanner(
          label: l10n.thhDisclaimerLabel,
          body: result.feragatname,
          background: colors.warningBg,
          border: colors.warningBorder,
          foreground: colors.warningText,
        ),
        if (result.mahkemeUyarisi) ...[
          const SizedBox(height: 12),
          _ThhNoticeBanner(
            label: l10n.thhCourtWarningLabel,
            body: l10n.thhCourtWarningBody,
            background: colors.chipBg(DayBucket.red),
            border: colors.ringRed,
            foreground: colors.chipText(DayBucket.red),
          ),
        ],
        const SizedBox(height: 20),
        Text(l10n.thhDraftSectionLabel, style: _sectionLabelStyle(colors)),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors.cardGradient,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.cardBorder),
            boxShadow: colors.cardShadow,
          ),
          child: SelectableText(
            filledText,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
        ),
        const SizedBox(height: 20),
        Text(l10n.thhInfoSectionLabel, style: _sectionLabelStyle(colors)),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.parasalSinirUyarisi,
                style: TextStyle(color: colors.sectionLabel, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              for (final channel in result.basvuruKanallari)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: TextStyle(color: colors.sectionLabel)),
                      Expanded(
                        child: Text(
                          channel,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThhRemedyChip extends StatelessWidget {
  final String label;
  final bool selected;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _ThhRemedyChip({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppPalette.primary : colors.iconBoxBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppPalette.primary : colors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : colors.sectionLabel,
          ),
        ),
      ),
    );
  }
}

/// Sonuç adımındaki feragatname/mahkeme uyarısı şeritleri — ortak bir
/// etiket+gövde düzeni paylaşır, yalnız renk paletiyle ayrışır.
class _ThhNoticeBanner extends StatelessWidget {
  final String label;
  final String body;
  final Color background;
  final Color border;
  final Color foreground;

  const _ThhNoticeBanner({
    required this.label,
    required this.body,
    required this.background,
    required this.border,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(body, style: TextStyle(color: foreground, fontSize: 12.5)),
        ],
      ),
    );
  }
}
