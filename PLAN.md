# Proposed implementation sequence

**First useful outcome:** Inspect a scrubbed Calendar publication on one Mac and push an approved iCalendar file to a selected folder. The folder can be local or managed by an existing sync provider. No Drawbridge server, external account or second Mac is needed. Calendar is the first product use case. The file exercise is a short test of the integration boundary.

## Implementation status

- [x] Development CLI and sandboxed Mac shell, shared fixture operations, Swift Testing and a SwiftBook comparison preview.
- [x] Approval-bound single-blob plans, simulated delivery, GRDB receipts and immutable fixture folder exports.
- [x] One narrow booking-reference scrubber, source and masked views, comparison and receipt history.
- [x] Per-key baselines, two folder conflict policies and six scripted replays with delayed, duplicated and reordered evidence.
- [x] Draft-only rule workbench, recorded mask spans, cleanup previews and age-based receipt thinning.
- [x] Synthetic UTC agenda and availability through both destinations, plus independent parser verification.
- [x] Finite daily series with a time zone, daylight saving transitions, moved and cancelled occurrences.
- [x] Folder readback and restart recovery with tests for a lost transaction, partial writes and competing publishers.
- [x] Built-in detector registry, overlap handling, clickable annotations and retained per-mask versions.
- [ ] Add managed removals with revalidation, all-day events and partial calendar refresh.
- [ ] Build explicit fingerprint enrollment, manual masks, the policy workbench and replay documents before live sources.

The phase descriptions below are acceptance targets. The fixture build implements parts of phases 1–5 and the history portion of phase 8. Keep the real-data gate closed.

## Working agreements

Track active work, decisions and remaining checks in these Markdown files. Use [StableVer](https://github.com/brandonbloom/StableVer) 0.x alpha rules. Expect breaking changes. Keep data loss and privacy regressions visible even during rapid iteration.

Practice optimistic CI/CD. Run focused checks locally, merge small changes promptly and verify integrated commits asynchronously on GitHub Actions. Track the exact verified revision. Fix or revert regressions promptly. Only promote verified builds for distribution. Never let untrusted changes run with release credentials.

Every milestone is CLI-first. Use Swift Argument Parser and shared handlers, then expose the same operations in the native UI before calling the feature complete. Run shared synthetic scenarios through both surfaces. Agent access remains limited to safe state. See [architecture tradeoffs](TECHNOLOGY.md) and the [sync proposal](SYNC.md).

## 1. Establish the Mac project and safe fixture runner

Set up [SwiftPM, XcodeGen, Mise, DocC and public CI](TECHNOLOGY.md). Create a sandboxed native app shell and CLI over the same statically registered Swift modules. Establish Swift Testing and SwiftBook fixtures. Verify a clean, signed development install without access to production state. Start with synthetic state, distinct development identity, fake clock and identifiers, privacy-safe logs and no real source permissions. Keep the app composition target responsible for connecting modules.

**Exit:** A clean checkout builds the app and runs fixture tests without credentials. Confirm the hosted runner toolchain separately. No contributor workflow has access to signing, release infrastructure or personal stores.

## 2. Push one blob to a discard target

Implement a minimal file domain over invented bytes and a discard destination analogous to `/dev/null`. Follow the [adapter contract](DESIGN.md#keep-the-push-engine-independent). Exercise plan, diff, approval binding, execution, simulated receipt and replay. Begin with one artifact and explicit synthetic-only permission to copy bytes. No projection language, EventKit or storage service.

**Exit:** The first push simulates an addition, an unchanged repeat is empty and a changed revision invalidates approval. Use a scripted destination to replay duplicated, reordered and delayed outcomes. A discard never counts as external delivery. No payload survives in its logs or target.

## 3. Change only the destination

Swap in a disposable folder. Use GRDB and explicit migrations for per-key baselines, observations, conflicts and explicit removals. Test simultaneous CLI and app attempts. Compare bytes, write atomically, detect external edits and reconcile interrupted operations. Reject path traversal, escaping symlinks and source/destination overlap. Limit writes to managed artifacts. Skip directory mirroring, file watching and general backup features.

**Exit:** Run the same suite against discard and folder. Inspect exact output bytes and test restart, out-of-space failure, unknown outcome, drift and deletion without touching unrelated files. A folder write acknowledges local storage only, never delivery by a downstream provider. Preserve an external edit even when an earlier acknowledgment arrives late. Configure two folder remotes with different conflict policies and verify the proposed effects in both interfaces.

## 4. Scrub one text part and inspect the result

Add the [rule core](RULES.md), explicit fingerprint enrollment, extraction, validators, bounded matching and [policy composition](POLICY.md). Use a UTF-8 body and an opaque output name. Add masked preview, stage selection, decision trace, manual masks, comparison and deterministic replay. Add policy and rule editors around this working path. Reject unsupported input instead of falling back to raw copy.

**Exit:** Keep the flight number, mask the booking reference and verify the preview against the stored bytes. Exercise repeated matches, overlap, Unicode, incomplete checks, hostile content and changed approvals. Try an alternative rule without writing anything. Change the source and detector, then inspect the earlier masked result and its original decision in both interfaces without recovering excluded data.

## 5. Change only the domain to synthetic Calendar

Map fictional events to typed fields and text parts. Build a rolling agenda and merged availability view. Encode a minimal iCalendar artifact for the folder and discard adapters. Validate the final serialization, including escaping, folding, time zones and remote-scoped identifiers. Show per-event decisions inside the whole-file diff.

**Exit:** The push engine and folder adapter need no Calendar-specific branches. Parse the output independently. Cover recurrence exceptions, cancellations, overlaps, daylight saving changes, all-day events and partial refresh. Changing only hidden fields cannot change public bytes, errors or disclosure receipts.

## 6. Prove the real-data boundary

Enforce [production isolation](SECURITY.md#proposed-production-boundary) for every entry point. Complete the protected store, Keychain access, agent refusals, artifact classification, reviewable exports and offline reproduction workflow. Implement scoped expungement and test that purged state cannot be silently reintroduced by a retry or restore. Start these tests during scaffolding and require them to pass before any real source, including private files.

**Exit:** Agent markers cause refusal before protected reads. Development builds remain isolated without markers. Copy and rename private test bundles and verify refusal. Seed canaries and check logs, errors, temporary files, persistence, diagnostics, clipboard, accessibility, notifications and simulated network output.

## 7. Replace synthetic input with read-only EventKit

Use a disposable calendar in an isolated build. Start with discard. Inspect actual projections and decisions before enabling a selected private folder. Test permission loss, newly discovered calendars, sleep, restart and missing accounts. Keep work sources excluded. Verify that missing data never becomes free time or a mass deletion.

**Exit:** Review and publish a scrubbed agenda and availability view. Open the generated files in an independent calendar reader. Show freshness, pending changes and acknowledgments. Withhold one event and verify the aggregate cannot imply false availability.

## 8. Make single-Mac use repeatable

Add change monitoring, scheduled replanning, pause and review controls, disclosure history and retention. Exercise exponential history thinning, configurable 30-day diagnostic retention and storage caps with a fake clock. Add encrypted, versioned settings export to a selected folder and reviewed local restore. Keep one authoritative local store. Plan signed and notarized direct downloads independently of public pull-request checks.

**Exit:** Restore into a clean profile without resuming publication. Rebind sources and credentials, compare with the destination and approve a new plan. Verify recovery limits for a lost key. Exercise unattended changes, stale input, failed removal and retry. A file destination cannot guarantee removal from downstream caches.

## Delivery beyond a folder

Test a subscription through an existing host or an existing calendar service only if needed. Review audience, authentication, caches and deletion before sharing. Do not publish personal data at a public URL by default. Defer custom hosting, MCP, Dot-specific servers and bidirectional source writes. Any necessary custom server is a separate Go project.

## Independent follow-ups

- **Shared filing app and SDK.** Explore extracting document intake, classification and revision tracking from a finance app into a separate filing engine. Test [local redaction and independent filing workflows](DESIGN.md#shared-document-filing-and-redaction) with one fictional invoice. Verify that finance and household apps can file it under different rules, review a scrubbed copy offline and leave the original intact without sharing libraries or triggering a push.
- **Multi-device control-plane sync.** Prototype app-encrypted CloudKit settings with iCloud Keychain. Test two Macs, key loss, offline conflicts, work separation and publisher handoff without duplicate pushes. Preserve single-Mac operation without iCloud.
- **Universal Feedback Bus.** Adopt [UFB](https://ufb.brandonbloom.name) when ready. Validate the actual outbound report against the reviewed preview with synthetic canaries. Keep feedback optional and separate from local debugging.
- **Detector enhancements.** Add contextual matching and evaluate automatic enrollment separately from explicit registration. Test stale manual masks before considering persistence across edits.
- **Optional local review.** Compare Apple Foundation Models with deterministic detection on invented cases. Test unavailable models, invalid results, refusal and prompt injection. No model decision can widen disclosure.
- **GitHub policy integration.** Preview and reconcile compatible custom patterns. Verify equivalent matches on synthetic fixtures and reject unsupported rules or private exports.
- **Standalone detection engine.** Extract the internal registry and detectors once the interfaces are exercised. Evaluate a Swift package, CLI, Git hooks and a restricted local service independently of the Mac UI.

## v1 candidate — Images

Add an image handler and evaluate Photos with a selected album. Implement [pixel and metadata review](INSPECTION.md#beyond-text) in the CLI and Mac inspector. Use the second handler to refine the content interface before exposing a plug-in SDK.

**Exit:** Seed synthetic images with EXIF GPS coordinates, capture times, device serial numbers, maker notes, IPTC captions, XMP tags and an unredacted thumbnail. Test rotated and mirrored images through OCR and permanent masking. Independently parse and decode the final export. Verify mask placement, allowlisted output properties only, no embedded originals or previews, and no sidecar files. Check that stripped values never reach logs or receipts.

## Deferred decisions

- How should manual masks survive edits, recurring events and changes in audience?
- How long should scrubbed review history remain available, and when should receipt failures block publishing?
- Which operations, if any, should accept remote proposals for local writes?
- Evaluate Mail and Messages separately. Add multi-page documents, audio or video only for demonstrated workflows.
