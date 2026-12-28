import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';

import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/utils/store_logo.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';

final pickStoreLogoProvider =
    Provider<Future<StoreLogo?> Function()>((ref) => () async {
          final file = await ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 768,
            maxHeight: 768,
            requestFullMetadata: false,
          );
          if (file == null) return null;
          if (await file.length() > StoreLogo.maxFileBytes) {
            throw const FormatException();
          }
          return compute(StoreLogo.prepare, await file.readAsBytes());
        });

class StoreProfileEditScreen extends ConsumerStatefulWidget {
  const StoreProfileEditScreen({super.key});

  @override
  ConsumerState<StoreProfileEditScreen> createState() =>
      _StoreProfileEditScreenState();
}

class _StoreProfileEditScreenState
    extends ConsumerState<StoreProfileEditScreen> {
  final _nameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  bool _initialised = false;
  bool _loading = false;
  bool _picking = false;
  StoreLogo? _logo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialised) {
      _initialised = true;
      _nameCtrl.text = ref.read(businessNameProvider);
      _logo = ref.read(settingsProvider).storeLogo;
      _taglineCtrl.text = ref.read(businessTaglineProvider);
      _phoneCtrl.text = ref.read(businessPhoneProvider);
      _addressCtrl.text = ref.read(businessAddressProvider);
      _panCtrl.text = ref.read(businessPanProvider);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _taglineCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _panCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    if (_picking || _loading) return;
    setState(() => _picking = true);
    try {
      final logo = await ref.read(pickStoreLogoProvider)();
      if (mounted && logo != null) setState(() => _logo = logo);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Logo belum bisa dibaca. Pilih PNG, JPG atau WebP dengan gambar gelap di latar terang.')));
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_picking || _loading) return;
    final old = ref.read(settingsProvider);
    final name = _nameCtrl.text.trim();
    final logoChanged = indonesiaOnly && _logo != old.storeLogo;
    setState(() => _loading = true);
    try {
      if (indonesiaOnly && (name != old.businessName || logoChanged)) {
        if (!await authorizeSettings(context, ref.read(databaseProvider),
                initialSetup: true) ||
            !mounted) {
          return;
        }
      }
      await ref.read(settingsProvider.notifier).setStoreProfile(
            name: name,
            tagline: _taglineCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            address: _addressCtrl.text.trim(),
            pan: _panCtrl.text.trim(),
            storeLogo: logoChanged ? _logo : null,
            clearLogo: logoChanged && _logo == null,
          );
      if (mounted) context.pop();
    } catch (e) {
      if (!indonesiaOnly) rethrow;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Profil belum tersimpan. Periksa ruang penyimpanan dan coba lagi.')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _receiptPreview(TextTheme tt) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Text('Tampilan di struk', style: tt.titleSmall),
      const SizedBox(height: 10),
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border:
              Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _nameCtrl,
            builder: (_, value, __) =>
                StoreReceiptHeader(name: value.text, logo: _logo),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton.icon(
          key: const ValueKey('pick-store-logo'),
          onPressed: _loading || _picking ? null : _pickLogo,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(_picking
              ? 'Memuat…'
              : _logo == null
                  ? 'Pilih logo'
                  : 'Ganti logo'),
        ),
        if (_logo != null)
          TextButton(
            onPressed: _loading || _picking
                ? null
                : () => setState(() => _logo = null),
            child: const Text('Hapus logo'),
          ),
      ]),
      Text(
          'Logo opsional. Pilih gambar yang jelas saat dicetak hitam putih. Nama dan logo ini juga dipakai saat mencetak ulang.',
          style: tt.bodySmall),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(posStrings.storeProfile)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // ── Business ──────────────────────────────────────────────────
          _label(posStrings.business, tt, cs),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    enabled: !_loading,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: posStrings.businessName1183,
                      prefixIcon: const Icon(Icons.storefront_rounded),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (indonesiaOnly) _receiptPreview(tt),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _taglineCtrl,
                    decoration: InputDecoration(
                      labelText: posStrings.tagline,
                      hintText: posStrings.eGFreshCoffeeAllDay,
                      prefixIcon: const Icon(Icons.short_text_rounded),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _panCtrl,
                    textCapitalization: TextCapitalization.characters,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: posStrings.panTaxRegistrationNo,
                      hintText: posStrings.posEG,
                      prefixIcon: const Icon(Icons.numbers_rounded),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ── Contact ───────────────────────────────────────────────────
          _label(posStrings.contact, tt, cs),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'[\d\s\+\-\(\)]')),
                    ],
                    decoration: InputDecoration(
                      labelText: posStrings.phone,
                      hintText: posStrings.shopPhoneNumberWithCountryCode,
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: posStrings.address,
                      hintText: posStrings.streetTownOrCity,
                      prefixIcon: const Icon(Icons.location_on_outlined),
                      border: const OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          // At least 56 high, taller when large text needs it.
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: 56, minWidth: double.infinity),
            child: FilledButton(
              onPressed: _loading || _picking ? null : _save,
              style: AppTheme.ctaButtonStyle(cs),
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(posStrings.saveProfile),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _label(String text, TextTheme tt, ColorScheme cs) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: tt.labelSmall?.copyWith(
          color: cs.onSurfaceVariant,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.1,
        ),
      ),
    );
