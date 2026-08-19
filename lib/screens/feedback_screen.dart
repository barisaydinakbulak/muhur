import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/feedback_service.dart';
import '../theme/app_theme.dart';

/// Profil'deki "Geri bildirim gönder" satırından ya da AI onay ekranındaki
/// "Sonuç hatalı mıydı?" bağlantısından açılır. Kendi [Scaffold]'u vardır —
/// push edilen ekranlarda Material atası eksikse tema gelmez.
///
/// Başarılı gönderimde `Navigator.pop(true)` döner; çağıran taraf isterse
/// bir onay SnackBar'ı gösterebilir (bkz. [ProfileScreen]).
class FeedbackScreen extends StatefulWidget {
  /// Testler için enjekte edilebilir; verilmezse gerçek Firestore üzerinden
  /// çalışan uygulama tembel oluşturulur.
  final FeedbackService? feedbackService;

  /// AI onay ekranından "Sonuç hatalı mıydı?" ile açılırken bağlamdan bilinen
  /// kategori (kategori: Hata) önceden seçilir. Diğer tüm girişlerde kategori
  /// BOŞ başlar — kullanıcı bilinçli seçmeden gönderemez (saha triyajını
  /// bozan "varsayılan Diğer" davranışı kaldırıldı).
  final FeedbackCategory? initialCategory;
  final String? initialMessage;

  const FeedbackScreen({
    super.key,
    this.feedbackService,
    this.initialCategory,
    this.initialMessage,
  });

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  late final FeedbackService _service =
      widget.feedbackService ?? FeedbackService();

  late FeedbackCategory? _category = widget.initialCategory;
  late final TextEditingController _messageController = TextEditingController(
    text: widget.initialMessage ?? '',
  );
  final _emailController = TextEditingController();

  bool _contactOk = false;
  bool _sending = false;
  String? _emailError;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    // Gönder butonu mesaj yazılırken/silinirken anında etkin/pasif olsun.
    _messageController.addListener(_handleMessageChanged);
  }

  void _handleMessageChanged() => setState(() {});

  /// Kategori seçilmeden ve mesaj boşken gönderim kapalı — kullanıcı ikisini
  /// de bilinçli doldurmadan "Gönder" tıklanamaz.
  bool get _canSubmit =>
      !_sending &&
      _category != null &&
      _messageController.text.trim().isNotEmpty;

  @override
  void dispose() {
    _messageController.removeListener(_handleMessageChanged);
    _messageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final l10n = AppLocalizations.of(context);
    final category = _category;
    if (category == null) return;
    final message = _messageController.text.trim();
    final email = _emailController.text.trim();

    setState(() {
      _emailError = (_contactOk && email.isEmpty)
          ? l10n.feedbackEmailRequired
          : null;
      _submitError = null;
    });
    if (_emailError != null) return;

    setState(() => _sending = true);
    try {
      await _service.submitFeedback(
        category: category,
        message: message,
        contactOk: _contactOk,
        email: _contactOk ? email : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _submitError = l10n.feedbackSendFailed('$e');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.feedbackScreenTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            _FormCard(
              colors: colors,
              children: [
                Text(
                  l10n.feedbackCategoryLabel,
                  style: TextStyle(
                    color: colors.sectionLabel,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in FeedbackCategory.values)
                      _CategoryChoiceChip(
                        label: _categoryLabel(l10n, category),
                        selected: _category == category,
                        colors: colors,
                        onTap: () => setState(() => _category = category),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            _FormCard(
              colors: colors,
              children: [
                Text(
                  l10n.feedbackMessageLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _messageController,
                  minLines: 5,
                  maxLines: 10,
                  decoration: InputDecoration(
                    hintText: l10n.feedbackMessageHint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _FormCard(
              colors: colors,
              children: [
                // Kart zemininin (DecoratedBox) arka plan rengi, ListTile'ın
                // ink/arka plan efektlerini en yakın Material atasına göre
                // boyamasını gizler — kendi şeffaf Material'ı ile sarmalanır.
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _contactOk,
                    onChanged: (value) => setState(() => _contactOk = value),
                    title: Text(
                      l10n.feedbackContactMeLabel,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
                if (_contactOk) ...[
                  const SizedBox(height: 4),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: l10n.feedbackEmailHint,
                      errorText: _emailError,
                    ),
                  ),
                ],
              ],
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Text(
                _submitError!,
                style: TextStyle(color: colors.ringRed, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _canSubmit ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _sending
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        l10n.feedbackSendButton,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _categoryLabel(AppLocalizations l10n, FeedbackCategory category) {
    return switch (category) {
      FeedbackCategory.bug => l10n.feedbackCategoryBug,
      FeedbackCategory.suggestion => l10n.feedbackCategorySuggestion,
      FeedbackCategory.other => l10n.feedbackCategoryOther,
    };
  }
}

/// Diğer ekranlardaki (ör. ürün ekleme formu) kart deseniyle tutarlı grup
/// kutusu: `colors.card` zemin + `colors.cardBorder` çerçeve + 14 radius.
class _FormCard extends StatelessWidget {
  final MuhurColors colors;
  final List<Widget> children;

  const _FormCard({required this.colors, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _CategoryChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _CategoryChoiceChip({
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
