import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/core/utils/link_uris.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/receipts/domain/receipt_text.dart';
import 'package:pos_app/features/receipts/presentation/receipt_pdf_service.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/orders/domain/order_number.dart';
import 'package:pos_app/features/review/application/review_controller.dart';
import 'package:pos_app/features/review/review_providers.dart';
import 'package:pos_app/features/usage/usage_providers.dart';
import 'package:pos_app/features/usage/domain/usage_event.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

final _receiptProvider =
    FutureProvider.family<ReceiptBodyData, int>((ref, orderId) async {
  final (businessName, storeLogo) = ref.watch(settingsProvider.select(
      (s) => (s.businessNameOrDefault, s.storeLogo)));
  final db = ref.read(databaseProvider);
  final order = await db.ordersDao.getById(orderId);
  if (order == null) {
    throw Exception(posStrings.orderNotFound((orderId).toString()));
  }
  final items = await db.ordersDao.getItems(orderId);
  final taxes = await db.ordersDao.getTaxBreakdown(orderId);
  final payments = await db.ordersDao.getPayments(orderId);
  Customer? customer;
  if (order.customerId != null) {
    customer = await db.customersDao.getById(order.customerId!);
  }
  PosTable? table;
  if (order.tableId != null) {
    table = await db.tablesDao.getById(order.tableId!);
  }
  return ReceiptBodyData(
    order: order,
    items: items,
    taxes: taxes,
    businessName: businessName,
    storeLogo: storeLogo,
    customer: customer,
    table: table,
    payments: payments,
  );
});

// ─── Screen ───────────────────────────────────────────────────────────────────

class ReceiptScreen extends ConsumerStatefulWidget {
  const ReceiptScreen({super.key, required this.orderId});
  final int orderId;

  @override
  ConsumerState<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends ConsumerState<ReceiptScreen> {
  // Captured up front: `ref` must not be used in dispose().
  // Null while Review reminder is off: the controller is never created.
  late final ReviewController? _review;

  @override
  void initState() {
    super.initState();
    _review = ref.read(featureOnProvider(Feature.reviewReminder))
        ? ref.read(reviewControllerProvider)
        : null;
  }

  @override
  void dispose() {
    // Fire-and-forget, after navigation settles — never during checkout or
    // over the receipt, and never awaited on a UI path.
    _review?.onReceiptDismissed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orderId = widget.orderId;
    final receiptAsync = ref.watch(_receiptProvider(orderId));
    final fmt = ref.watch(currencyFormatterProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(posStrings.receipt),
        automaticallyImplyLeading: false,
        actions: [
          receiptAsync.maybeWhen(
            data: (data) => _ShareMenu(
              data: data,
              fmt: fmt,
              onShared: () => ref
                  .read(usageCounterProvider)
                  .record(UsageEvent.receiptShared),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      bottomNavigationBar: const _NewSaleBar(),
      body: receiptAsync.when(
        data: (data) => ReceiptBody(data: data, fmt: fmt),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(posStrings.error((e).toString()))),
      ),
    );
  }
}

// ─── Share menu ───────────────────────────────────────────────────────────────

enum _ShareAction { share, pdf, sms, email, copy }

class _ShareMenu extends StatelessWidget {
  const _ShareMenu(
      {required this.data, required this.fmt, required this.onShared});
  final ReceiptBodyData data;
  final CurrencyFormatter fmt;

  /// Counts the share (usage counter); called once a share is handed off.
  final VoidCallback onShared;

  Future<void> _handle(BuildContext context, _ShareAction action) async {
    final text = buildReceiptText(data, fmt);
    switch (action) {
      case _ShareAction.share:
        try {
          final result = await Share.share(text);
          if (result.status == ShareResultStatus.success) onShared();
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text(
                    'Struk belum dibagikan. Pilih Salin struk lalu tempel di WhatsApp.')));
          }
        }
      case _ShareAction.pdf:
        try {
          await downloadReceiptPdf(context,data,fmt);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('PDF belum bisa dibagikan. Coba lagi atau pilih Salin struk.')));
          }
        }
      case _ShareAction.copy:
        await Clipboard.setData(ClipboardData(text: text));
        onShared();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(posStrings.receiptCopied)),
          );
        }
      case _ShareAction.sms:
        final phone = await _resolveContact(
          context,
          existing: data.customer?.phone,
          label: posStrings.phoneNumber,
          hint: posStrings.phoneNumberWithCountryCode,
          keyboard: TextInputType.phone,
        );
        if (phone == null || !context.mounted) return;
        final uri = Uri.parse(smsLink(phone, body: text));
        if (await _launch(context, uri, fallbackText: text)) onShared();
      case _ShareAction.email:
        final addr = await _resolveContact(
          context,
          existing: data.customer?.email,
          label: posStrings.emailAddress,
          hint: 'name@example.com',
          keyboard: TextInputType.emailAddress,
        );
        if (addr == null || !context.mounted) return;
        final uri = Uri.parse(mailtoLink(
          addr,
          subject: posStrings.receipt1072(
              (data.businessName).toString(), (data.order.billNo).toString()),
          body: text,
        ));
        if (await _launch(context, uri, fallbackText: text)) onShared();
    }
  }

  /// Whether an app took the link (the share is counted only then).
  Future<bool> _launch(BuildContext context, Uri uri,
      {required String fallbackText}) async {
    final messenger = ScaffoldMessenger.of(context);
    bool ok;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false; // PlatformException: nothing handles the link
    }
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: fallbackText));
      messenger.showSnackBar(
        SnackBar(
          content: Text(posStrings.noAppFoundReceiptCopiedToClipboard),
        ),
      );
    }
    return ok;
  }

  Future<String?> _resolveContact(
    BuildContext context, {
    required String? existing,
    required String label,
    required String hint,
    required TextInputType keyboard,
  }) async {
    final controller = TextEditingController(text: existing ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AppDialog(
        title: Text(posStrings.sendTo),
        content: TextField(
          controller: controller,
          keyboardType: keyboard,
          autofocus: true,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(posStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(posStrings.send),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return null;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_ShareAction>(
      icon: const Icon(Icons.ios_share_rounded),
      tooltip: posStrings.sendReceipt,
      onSelected: (a) => _handle(context, a),
      itemBuilder: (_) => [
        if (indonesiaOnly)
          const PopupMenuItem(
            value: _ShareAction.pdf,
            child: ListTile(
              leading: Icon(Icons.picture_as_pdf_outlined),
              title: Text('Bagikan PDF'),
              contentPadding: EdgeInsets.zero),
          ),
        if (indonesiaOnly)
          const PopupMenuItem(
            value: _ShareAction.share,
            child: ListTile(
                leading: Icon(Icons.share_outlined),
                title: Text('WhatsApp atau aplikasi lain'),
                contentPadding: EdgeInsets.zero),
          ),
        if (!indonesiaOnly)
          PopupMenuItem(
            value: _ShareAction.sms,
            child: ListTile(
              leading: const Icon(Icons.sms_outlined),
              title: Text(posStrings.sendBySms),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (!indonesiaOnly)
          PopupMenuItem(
            value: _ShareAction.email,
            child: ListTile(
              leading: const Icon(Icons.mail_outline_rounded),
              title: Text(posStrings.sendByEmail),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        PopupMenuItem(
          value: _ShareAction.copy,
          child: ListTile(
            leading: const Icon(Icons.copy_rounded),
            title: Text(posStrings.copyText),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}

// ─── New sale bar ─────────────────────────────────────────────────────────────

class _NewSaleBar extends StatelessWidget {
  const _NewSaleBar();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Material(
      color: cs.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset + 16),
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: FilledButton.icon(
            icon: const Icon(Icons.add_rounded),
            label: Text(posStrings.newSale),
            onPressed: () => context.go('/pos'),
            style: AppTheme.ctaButtonStyle(cs),
          ),
        ),
      ),
    );
  }
}
