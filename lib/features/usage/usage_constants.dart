/// Owner decisions and user-facing wording for the usage summary and the
/// feedback ask. Each is a single constant so it can be flipped or reworded
/// in one place.
library;

import 'package:pos_app/l10n/pos_locale.dart';

/// Whether the on-device usage counter is on until the shopkeeper turns it
/// off ("Stop counting"). Owner decision: on from first launch.
const bool kUsageCountingDefaultOn = true;

/// Whether the one-time disclosure line ([kUsageDisclosureText]) is shown.
const bool kUsageFirstRunDisclosure = true;

/// The one-time, non-modal disclosure (SnackBar). Shown to new installs and
/// to existing installs upgrading to this version alike: it is keyed on
/// "disclosure shown" being absent from the usage box.
final kUsageDisclosureText = posStrings.openPosCountsWhichFeaturesYouUse;

/// Action label on the disclosure; opens the feedback & usage screen.
final kUsageDisclosureAction = posStrings.usageSummary;

/// Title of the feedback & usage screen.
final kUsageScreenTitle = posStrings.feedbackUsageSummary;

/// Instruction at the top of the feedback & usage screen.
final kFeedbackInstruction = posStrings.chooseTheFeatureYouDLikeUs;

/// Friendly offline-first line shown under the instruction (UI only; never
/// part of the sent text).
final kOfflineFirstLine = posStrings.openPosWorksOfflineFirstTextBased;

/// Shorter form of [kOfflineFirstLine] used on the timed ask.
final kOfflineFirstShortLine = posStrings.openPosWorksOfflineFirst;

/// Under the counts on the Usage summary screen (UI only, not sent):
/// popping back to a screen counts it again.
final kUsageScreenCountsNote = posStrings.screenCountsAreTimesTheScreenWas;

/// Under "Stop counting" while it is on.
final kUsageCountingOffNote = posStrings.countingIsOffYourEarlierCountsAre;

/// Question above the feature-area choices.
final kFeedbackAreaQuestion = posStrings.whichPartOfOpenPosShouldWe;

/// The single question of the timed ask (a SnackBar after a receipt is
/// closed, see `UsageAskController`).
final kFeedbackAskText = posStrings.whatSTheOneThingYouD;

/// Action on the timed ask; opens the feedback & usage screen.
final kFeedbackAskAction = posStrings.tellUs;

/// Support screen row.
final kFeedbackSupportRowTitle = posStrings.sendFeedbackUsage;
final kFeedbackSupportRowSubtitle = posStrings.tellUsWhatToImproveAndSee;

/// Longest message the shopkeeper can type.
const kFeedbackMessageMaxLength = 500;

/// Where a summary is sent — only ever by the shopkeeper, through WhatsApp
/// or their mail app (the app itself never sends anything).
const kUsageWhatsAppNumber =
    indonesiaOnly ? '6283160697880' : '9779802850777';
const kUsageEmailAddress = 'mail@brandbuilder.com.np';
final kUsageEmailSubject = posStrings.openPosUsageSummary;

/// wa.me links longer than this go to the share sheet as a .txt file
/// instead (some WhatsApp builds and browsers truncate long links).
const kWhatsAppMaxUrlLength = 2000;

/// File name of the .txt handed to the share sheet.
const kUsageSummaryFileName = 'open-pos-usage-summary.txt';

/// Shown (with the summary copied to the clipboard) when WhatsApp or the
/// mail app did not open.
final kUsageWhatsAppUnavailable = posStrings.whatsappDidnTOpenTheSummaryWas;
final kUsageEmailUnavailable =
    posStrings.noMailAppOpenedTheSummaryWas((kUsageEmailAddress).toString());

/// Shown when a long summary went to the share sheet as a .txt file.
final kUsageSharedAsFileHint = indonesiaOnly
    ? posStrings.usageSummarySharedAsFileToWhatsapp
    : posStrings.theSummaryIsTooLongForA((kUsageEmailAddress).toString());

/// Heading of the live preview. The email adds only the fixed subject.
final kUsagePreviewHeading =
    posStrings.previewTheTextThatWillBeSent((kUsageEmailSubject).toString());
