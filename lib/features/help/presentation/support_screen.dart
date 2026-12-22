import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/core/whats_new/release_notes.dart';
import 'package:pos_app/core/whats_new/whats_new_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_app/core/app_version.dart';
import 'package:pos_app/features/help/support_contact.dart';
import 'package:pos_app/features/review/domain/review_prompter.dart';
import 'package:pos_app/features/review/review_providers.dart';
import 'package:pos_app/features/side_nav/presentation/side_nav.dart';
import 'package:pos_app/features/usage/presentation/usage_host.dart';
import 'package:pos_app/features/usage/usage_constants.dart';

class SupportScreen extends ConsumerWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    if (indonesiaOnly) {
      return Scaffold(
        drawer: const PosDrawer(),
        appBar: AppBar(title: const Text('Bantuan')),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          Row(children: [
            Image.asset('assets/images/app_icon_144.png',
                width: 44, height: 44, excludeFromSemantics: true),
            const SizedBox(width: 12),
            Expanded(
                child: Text(kasirName,
                    style:
                        tt.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          const Text('Versi $kAppVersionFull · Linggau AI Studio'),
          const SizedBox(height: 18),
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Panduan kasir'),
              subtitle: const Text('Baca panduan tanpa internet.'),
              onTap: () => context.push('/help/learn')),
          const Divider(),
          const SizedBox(height: 16),
          Text('Hubungi Linggau AI Studio', style: tt.titleMedium),
          const Text(
              'WhatsApp akan terbuka di luar aplikasi. Pesan dikirim setelah Anda menekan Kirim di WhatsApp. Jangan kirim PIN atau cadangan toko.'),
          const SizedBox(height: 14),
          FilledButton.icon(
              key: const ValueKey('support-whatsapp'),
              onPressed: () => openSupportWhatsAppOrExplain(context),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Buka WhatsApp', textAlign: TextAlign.center)),
          const Text(kSupportWhatsAppDisplay, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Lisensi dan hak cipta'),
              subtitle: const Text(
                  'Dikembangkan dari Open POS (MIT).\nCopyright (c) 2026 Open POS contributors.'),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: kasirName,
                  applicationIcon: Image.asset('assets/images/app_icon_144.png',
                      width: 56, height: 56),
                  applicationVersion: kAppVersion)),
        ]),
      );
    }
    return Scaffold(
      drawer: const PosDrawer(),
      appBar: AppBar(title: Text(posStrings.support)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader(posStrings.contact, tt, cs),
          FilledButton.icon(
            key: const ValueKey('support-whatsapp'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.chat_rounded),
            label: Text(posStrings.chatOnWhatsapp),
            onPressed: () => openSupportWhatsAppOrExplain(context),
          ),
          const SizedBox(height: 6),
          Text(
            kSupportWhatsAppDisplay,
            textAlign: TextAlign.center,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            kOfflineFirstLine,
            key: const ValueKey('support-offline-first-line'),
            textAlign: TextAlign.center,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          Align(
            child: TextButton.icon(
              key: const ValueKey('support-email'),
              icon: const Icon(Icons.email_outlined, size: 18),
              label: Text(posStrings.orEmail((kSupportEmail).toString())),
              onPressed: () => openSupportMailOrExplain(context),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(posStrings.resources, tt, cs),
          // Replaces the old "Report a Bug" / "Request a Feature" rows.
          // Always shown: feedback is welcome even with usage counting off.
          _SupportTile(
            key: const ValueKey('support-feedback-usage'),
            icon: Icons.forum_outlined,
            title: kFeedbackSupportRowTitle,
            subtitle: kFeedbackSupportRowSubtitle,
            cs: cs,
            tt: tt,
            onTap: () => context.push(kUsageRoute),
          ),
          if (storeReviewSupported)
            _SupportTile(
              icon: Icons.star_outline_rounded,
              title: posStrings.rateOpenPos,
              subtitle: posStrings.leaveAReviewOnTheStore,
              cs: cs,
              tt: tt,
              onTap: () => ref
                  .read(reviewPrompterProvider)
                  .openStoreListing(appStoreId: kAppStoreId),
            ),
          const SizedBox(height: 20),
          _SectionHeader(posStrings.moreFromTheTeam, tt, cs),
          _UpgradeCard(
            icon: Icons.rocket_launch_rounded,
            title: 'RebuzzPOS',
            subtitle: posStrings.onlinePosWithAdditionalFeatures,
            gradient: const [AppTheme.matteBlack, AppTheme.stormGrey],
            cs: cs,
            tt: tt,
            onTap: () => openRebuzzSiteOrExplain(context),
          ),
          const SizedBox(height: 20),
          _SectionHeader(posStrings.appInfo, tt, cs),
          _InfoRow(
              label: posStrings.version, value: kAppVersion, cs: cs, tt: tt),
          _InfoRow(
              label: posStrings.releaseBuild,
              value: kAppBuildNumber,
              cs: cs,
              tt: tt),
          const SizedBox(height: 8),
          if (currentReleaseNote(kAppVersion) case final note?)
            _SupportTile(
              icon: Icons.celebration_outlined,
              title: posStrings.whatSNew791,
              subtitle: posStrings.changesInVersion((note.version).toString()),
              cs: cs,
              tt: tt,
              onTap: () => showWhatsNewDialog(context,
                  notes: [note],
                  headline: posStrings.whatSNewIn((note.version).toString())),
            ),
          if (currentReleaseNote(kAppVersion) != null)
            const SizedBox(height: 8),
          _SupportTile(
            icon: Icons.description_outlined,
            title: posStrings.openSourceLicences,
            subtitle: posStrings.fontsAndLibrariesOpenPosIsBuilt,
            cs: cs,
            tt: tt,
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Open POS',
              applicationVersion: kAppVersion,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpgradeCard extends StatelessWidget {
  const _UpgradeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.cs,
    required this.tt,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final ColorScheme cs;
  final TextTheme tt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = cs.brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? [
                    gradient[0].withValues(alpha: 0.25),
                    gradient[1].withValues(alpha: 0.12),
                  ]
                : [
                    gradient[0].withValues(alpha: 0.10),
                    gradient[1].withValues(alpha: 0.06),
                  ],
          ),
          border: Border.all(
            color: dark
                ? gradient[0].withValues(alpha: 0.30)
                : gradient[0].withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradient,
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: tt.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: tt.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              color: gradient[0],
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text, this.tt, this.cs);
  final String text;
  final TextTheme tt;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          text.toUpperCase(),
          style: tt.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      );
}

class _SupportTile extends StatelessWidget {
  const _SupportTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.cs,
    required this.tt,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final ColorScheme cs;
  final TextTheme tt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: Icon(icon, color: cs.primary),
          title: Text(title,
              style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          trailing:
              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          onTap: onTap,
        ),
      );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.cs,
    required this.tt,
  });
  final String label;
  final String value;
  final ColorScheme cs;
  final TextTheme tt;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Text(label,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const Spacer(),
            Text(value,
                style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
