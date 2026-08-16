import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/batch_scan_queue_controller.dart';
import '../theme/app_theme.dart';

/// Toplu tarama kuyruğu işlenirken gösterilen, tam ekran OLMAYAN ilerleme
/// paneli — "3/7 işleniyor" başlığı + her belge için satır satır durum +
/// iptal butonu. [showBatchScanProgressDialog] ile açılır, kuyruk bitince
/// (ya da iptal edilince) çağıran taraf kapatır.
class BatchScanProgressDialog extends StatelessWidget {
  final BatchScanQueueController controller;

  const BatchScanProgressDialog({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);

    return PopScope(
      canPop: false,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 440),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final headerCount = controller.isDone
                  ? controller.total
                  : (controller.currentIndex + 1).clamp(0, controller.total);
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.batchScanProgressTitle(headerCount, controller.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: controller.items.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) => _BatchItemRow(
                          item: controller.items[index],
                          colors: colors,
                          l10n: l10n,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (!controller.isDone)
                      OutlinedButton(
                        key: const Key('batchScanCancelButton'),
                        onPressed: controller.isCancelled
                            ? null
                            : controller.cancel,
                        child: Text(
                          controller.isCancelled
                              ? l10n.batchScanCancellingLabel
                              : l10n.batchScanCancelButton,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BatchItemRow extends StatelessWidget {
  final BatchScanItem item;
  final MuhurColors colors;
  final AppLocalizations l10n;

  const _BatchItemRow({
    required this.item,
    required this.colors,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 20, height: 20, child: _statusIcon(colors)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.input.displayName,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 1),
              Text(
                _statusText(l10n),
                style: TextStyle(fontSize: 11, color: colors.sectionLabel),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statusIcon(MuhurColors colors) {
    switch (item.status) {
      case BatchScanItemStatus.queued:
        return Icon(
          Icons.schedule,
          size: 16,
          color: colors.sectionLabel.withValues(alpha: 0.6),
        );
      case BatchScanItemStatus.processing:
        return const CircularProgressIndicator(strokeWidth: 2);
      case BatchScanItemStatus.success:
        return Icon(Icons.check_circle, size: 18, color: colors.ringGreen);
      case BatchScanItemStatus.error:
        return Icon(Icons.error_outline, size: 18, color: colors.ringRed);
      case BatchScanItemStatus.limitSkipped:
        return Icon(Icons.lock_outline, size: 18, color: colors.ringAmber);
      case BatchScanItemStatus.cancelled:
        return Icon(
          Icons.remove_circle_outline,
          size: 18,
          color: colors.sectionLabel,
        );
    }
  }

  String _statusText(AppLocalizations l10n) {
    switch (item.status) {
      case BatchScanItemStatus.queued:
        return l10n.batchStatusQueued;
      case BatchScanItemStatus.processing:
        return l10n.batchStatusProcessing;
      case BatchScanItemStatus.success:
        final store = item.result?.store;
        return (store != null && store.isNotEmpty)
            ? l10n.batchStatusSuccessWithStore(store)
            : l10n.batchStatusSuccess;
      case BatchScanItemStatus.error:
        return l10n.batchStatusError;
      case BatchScanItemStatus.limitSkipped:
        return l10n.batchStatusLimitSkipped;
      case BatchScanItemStatus.cancelled:
        return l10n.batchStatusCancelled;
    }
  }
}
