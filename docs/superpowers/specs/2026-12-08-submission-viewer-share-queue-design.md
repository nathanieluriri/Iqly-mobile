# Submission viewer, sharing, and queue audit

## Goal

Make the mobile result actions feel like the rest of the app: View submission opens the same expandable sheet pattern as Quick polls, Share your win opens a real native share surface, and durable judging writes use the existing local-first queue.

## Mobile submission viewer

- Add a routed submission viewer at `/submissions/:id/result/view`.
- Open it from the result screen with the already loaded `SubmissionItem` as route `extra`.
- Render the phone sheet with `sheetPage`, `IqScrim.sheet`, and the Quick polls geometry: 52 px below the status bar, 28 px top radius, `IqTopBarVariant.sheet`, and corners that square as `IqSheetRoute.liftOf` reaches 1.
- Expanding the sheet pushes the existing `/submissions/:id` detail page with `Arrival.sheet`. The detail page already has the proper page top bar, provider-backed loading, retry state, and back behavior.
- Preserve the current 560 px tablet dialog.
- Keep the current viewer content: brief hero, business row, brief sections, deliverable prompts, and answers.

## Mobile sharing

- Add `share_plus`, `cross_file`, and `gal`.
- Implement `DeviceShareService`:
  - `shareImage` calls `SharePlus.instance.share` with `XFile.fromData` and `fileNameOverrides`.
  - `shareImageTo` uses the system share sheet for every named target because `share_plus` cannot reliably attach a PNG directly to those apps.
  - `saveImage` writes the PNG through `gal` and returns false when access is refused.
- Override `shareServiceProvider` with `DeviceShareService` in `main.dart`.
- Harden `ShareSheet` handoff: reset busy state in `finally`, show an error toast when capture or sharing fails, and keep the sheet open for retry.
- Keep Copy link behavior, with an error toast if the clipboard write fails.

## Web parity

- The web submission detail is already a routed full page with a back bar, loading, error, and retry states. No viewer change is needed.
- The web Share your win action already uses `navigator.share` with clipboard fallback. No share change is needed unless verification finds a concrete failure.

## Queue audit

Scope: durable judging and review writes. Money, authentication, KYC, team security, read receipts, and final publication remain online-only.

Add queue kinds, factories, client policy entries, provider registration, and API replay routes for:

- Review favorite: `PUT /reviews/challenges/:id/submissions/:submissionId/favorite`
- Review tags: `PUT /reviews/challenges/:id/tags`
- Review stage: `PUT /reviews/challenges/:id/stage`
- Review scores: `PUT /reviews/challenges/:id/submissions/:submissionId/scores`
- Tie decision: `POST /judging/challenges/:id/ties`
- Winner draft: `PUT|DELETE /winners/challenges/:id/draft`

Convert the focus-mode review hooks, the board tie hook, the winner draft hook, and the legacy judging sourced mutations for shortlist, stage, marks, and ties. Queued paths must not invalidate early; the provider reconciles after the server reaches a terminal result.

The previously implemented highlight delete queue remains part of this change.

## Verification

- Mobile: `dart format`, `flutter analyze`, and a focused manual check of the sheet, expansion, share targets, copy link, and save image.
- Platform: changed-file Biome, brand typecheck, and `git diff --check`.
- No new tests will be authored. Existing CI remains the shipment gate.

## Non-goals

- No redesign of the web submission page.
- No queueing of financial, authentication, KYC, team-security, read-receipt, or final-publication writes.
- No change to the native share target list.
