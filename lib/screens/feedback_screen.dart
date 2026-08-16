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

  /// AI onay ekranından "Sonuç hatalı mıydı?" ile açılırken önceden seçili
  /// kategori (kategori: Hata) ve mesaj alanına eklenen bağlam.
  final FeedbackCategory initialCategory;
  final String? initialMessage;

  const FeedbackScreen({
    super.key,
    this.feedbackService,
    this.initialCategory = FeedbackCategory.other,
    this.initialMessage,
  });

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  late final FeedbackService _service =
      widget.feedbackService ?? FeedbackService();

  late FeedbackCategory _category = widget.initialCategory;
  late final TextEditingController _messageController = TextEditingController(
    text: widget.initialMessage ?? '',
  );
  final _emailController = TextEditingController();

  bool _contactOk = false;
  bool _sending = false;
  String? _messageError;
  String? _emailError;
  String? _submitError;

  @override
  void dispose() {
    _messageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final message = _messageController.text.trim();
    final email = _emailController.text.trim();

    setState(() {
      _messageError = message.isEmpty ? l10n.feedbackMessageRequired : null;
      _emailError = (_contactOk && email.isEmpty)
          ? l10n.feedbackEmailRequired
          : null;
      _submitError = null;
    });
    if (_messageError != null || _emailError != null) return;

    setState(() => _sending = true);
    try {
      await _service.submitFeedback(
        category: _category,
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
            const SizedBox(height: 20),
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
                errorText: _messageError,
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _contactOk,
              onChanged: (value) => setState(() => _contactOk = value),
              title: Text(
                l10n.feedbackContactMeLabel,
                style: const TextStyle(fontSize: 13.5),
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
            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Text(
                _submitError!,
                style: TextStyle(color: colors.ringRed, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _sending ? null : _submit,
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
