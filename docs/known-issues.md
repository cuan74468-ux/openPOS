# Known issues

Defects that are recorded but not yet fixed, each with the test that proves it.

## D5: Top products ex-VAT split with mixed included and added-on VAT — FIXED

Fixed in schema 25 (PR #15, ikut rilis 1.8.0): each order line now stores its own included-tax share in `order_items.inclusive_tax`, and `OrdersDao.topSellingProductsForPeriod` splits from that column instead of sharing the order's included VAT by tax share. Regression test `test/core/database/top_products_mixed_vat_test.dart` runs unskipped.

> Catatan: temuan C1–C3 di bawah hanya berlaku untuk build `cloud` (Google Play, opsional). Build `offline` yang diterbitkan di GitHub tidak memuat kode cloud dan tidak punya izin INTERNET.

## C1: Cloud backup: backups are not encrypted by the app, and the server chooses what to offer

Cloud backups are stored on our server as the same zip a backup on the device is. The app does not encrypt them (owner decision, 2026-12-06): they travel over HTTPS, sit in a private storage bucket, and are restored by signing in with Apple. There is no passphrase and no recovery key.

- Who can read a backup: the account's owner (anyone who can sign in with that Apple ID), and anyone with access to the server project (the operator, and the hosting provider). The app and its texts must never say backups are encrypted by the app, end-to-end encrypted, or unreadable by us.
- What keeps accounts apart is server rules only: every request acts for the signed-in user, storage rules allow a user only their own folder, and download links are for one file and last 60 seconds. They are described and tested in the backend repository (README "Who can reach a backup").
- The server decides what `list-backups` returns and which file it serves, and can withhold, delete or change backups.
- SHA-256 is a corruption check only. The app sends the zip's SHA-256 with `begin-upload`, the server returns it in the list, and the app compares it after a download. A backup listed without one is not downloaded at all. The download stops at the first byte past the listed size, and a file that is not exactly that size is refused. A file that does not match is deleted and the app says "This backup is damaged and can't be restored." It catches a file damaged on the way or at rest. It does not catch a change made by someone who can also change the listed value.
- The final restore confirmation shows the date and device from the zip's own manifest, and warns and defaults to Cancel when that date is not within listed − 2 h to listed + 10 min. The manifest is part of the file, so this catches a mix-up, not a deliberate change.
- The app refuses a backup made by a newer version twice: from the list before downloading, and from the zip's manifest after (the file is deleted).
- Partial defence against missing backups: when this device's last cloud backup is newer than every listed backup, the list and the first restore dialog say "Newer backups from this device are missing from the list." Deleting this device's newest backup by hand shows the same note.
- Proof: `test/features/cloud_backup/cloud_controller_test.dart`, groups "51c: restore checks" and "51c: backup and restore with no key"; `test/features/cloud_backup/plain_wording_test.dart`.

## C2: Cloud backup: a new or reinstalled device has no history to compare

On a new or reinstalled device there is no local backup history, so an old backup offered as the latest is caught only by the date shown in the restore confirmation.

- Why: the missing-backups note needs this device's own last backup time, which a new or reinstalled device does not have.
- Proof: "an older backup listed with a fresh date: dateMismatch" in `test/features/cloud_backup/cloud_controller_test.dart` (no note, only the date warning).

## C3: Cloud backup: backups made by test builds before 2026-12-06 cannot be restored

Test builds of the earlier design uploaded encrypted files, with no SHA-256 in the list. The app no longer has that code and never restores a backup it has no SHA-256 for, so those backups are listed but refused, before anything is downloaded, with "This backup was made by a test version of Open POS and can't be restored. Delete it and back up again." No released version made such a backup.

- Proof: "an old encrypted backup (no sha256 listed) is refused before any download" in `test/features/cloud_backup/cloud_controller_test.dart`.
