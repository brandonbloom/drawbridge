# System design

Drawbridge prepares a limited view of a source on the Mac and pushes it to a remote. A remote is a destination with a defined audience, publication policy and synchronization contract. The Mac initiates transfers. There is no inbound agent API, tunnel to local tools or queue of arbitrary queries for the Mac to execute.

## Shared document filing and redaction

A finance app could use Drawbridge’s redaction tools locally when preparing a document for review. The same app could contribute its document intake and organization code to a separate filing SDK. A standalone filing app, the finance app and a household paperwork app could all use that SDK. Each app would choose its own filing rules, library and access permissions.

For example, a furnace invoice serves two purposes. Finance needs the vendor, total and payment date. A home maintenance record needs the equipment model, service date and warranty terms. Both workflows can reuse document intake, classification and revision tracking without granting either app access to the other’s library.

The filing engine owns the original and its revisions. An authorized app can pass selected content to an in-process redaction module and review a scrubbed copy without configuring a remote. Filing a document grants no permission to publish it. If the user chooses to share a copy, Drawbridge applies the destination policy and validates the final bytes before approval.

## Two planes

| | Control plane | Data plane |
| --- | --- | --- |
| What moves | Settings, detector definitions, protected fingerprints and policies | Selected calendar records, free intervals and other approved content |
| Example | Export a compatible detector to GitHub secret scanning | Push a scrubbed agenda to a remote used by Dot |
| Local review | Which rules or settings change, where they apply and whether disclosure increases | Which records and fields the destination gains or loses |
| Sync state | Configuration versions and conflicts | Last acknowledged publication, pending changes and expiry per remote |

A GitHub rule export is a policy integration. Keep it out of the list of data remotes. Both planes can reuse version comparison and retry machinery. They need separate permissions, credentials, histories and review screens.

## Keep the push engine independent

Separate three jobs. The **domain** knows what a change means, such as a file revision or a calendar cancellation. The **push engine** knows how to compare, approve, deliver and reconcile artifacts. The **destination** knows how to store bytes and report outcomes. The app wires them together.

```text
Source → domain projection → policy → domain encoder → output check
                                                           ↓
                                         validated artifact set
                                                           ↓
                                  push engine → destination adapter
```

A domain supplies a coverage status, an opaque publication key, the revision and validated bytes for each independently replaceable artifact, plus explicit removals and any atomic grouping requirements. Keep the private source mapping and decision trace local. A destination declares supported operations, size limits, conditional writes and acknowledgment behavior. Reject incompatible combinations before sending. The generic engine never imports EventKit, interprets a calendar field or opens a source. A folder destination never renders an invitation. The encoder runs before approval so the bytes reviewed are the bytes sent.

The first contract test sends invented bytes to a discard target. It executes the ordinary validation and push path but retains no payload and reports a **simulated** result. Its isolated baseline cannot advance another remote's history. Next, replace the target with a folder without changing the file domain. Finally replace the file domain with Calendar without changing either destination. Resist a public plug-in API until those substitutions work.

See [synchronization and history](SYNC.md) for the proposed key space, conflict evidence and adapter capability matrix. Treat the last acknowledgment as evidence about an operation. Another writer may already have changed the target.

## Configuring a remote

See [disclosure policies](POLICY.md) for how grants and restrictions compose. Choose the audience, destination, source accounts and calendars, time window, fields, detector profile, review requirements, schedule and retention. Keep personal and work scopes separate, including their registries and sync destinations. Exclude unselected sources and newly discovered fields by default. A rule permitting a title on one calendar grants nothing on another.

For a briefing, allow start, end and scrubbed title. Exclude attendees, links, location, attachments and notes. For availability, read only the information needed to compute occupied intervals, merge overlaps and publish the complement within a bounded window. Changing a hidden title must leave the availability publication unchanged, including identifiers and update metadata.

Clients sharing a remote must be entitled to the same view. Authenticate readers at the destination. Use separate views when permissions differ. Removing a reader from a shared view requires destination support for individual revocation.

## From a source record to a publication

1. **Select.** Check the source scope, permissions, freshness and coverage. Distinguish an authoritative empty result from a failed or partial refresh. A missing calendar must never turn into a free day or a mass deletion.
2. **Project.** A source adapter maps permitted fields into typed content parts and structured values. For excluded fields, record the policy decision without copying the value into the detector input.
3. **Detect.** Run the selected [detectors](RULES.md) locally. Findings refer to regions of a specific content revision. Treat all source material as untrusted input.
4. **Apply policy.** Resolve findings into actions such as mask, replace, omit or hold for review. A permissive decision cannot restore a field excluded earlier.
5. **Validate.** Build a fresh destination record from approved values. Check the encoded payload, including metadata, identifiers and derived fields. Omit unsupported content or hold the record if safe encoding is impossible.
6. **Plan.** Compare the proposed view and observed destination against the last common baseline. Surface additions, updates, removals, unresolved decisions and increases in disclosure.
7. **Publish.** Recheck authorization and plan validity, send only the approved changes and record what the destination acknowledged.

### Content and adapters

A record retains its native structure. A calendar adapter can present title, location and notes as separate text parts in one editor. Dates and recurrence remain structured values under field policy. Each part has a local identity and revision. The adapter maps scrubbed parts back to their fields without parsing the displayed document. Display labels and inspector annotations never become payload fields.

| Boundary | Responsibility |
| --- | --- |
| Source adapter | Read a narrow selection, report freshness, project parts and preserve field mappings |
| Detector | Return findings tied to regions of a part |
| Content handler | Render, select, compare and permanently apply approved transformations |
| Destination adapter | Encode allowed values, report capabilities and reconcile acknowledgments |

Start with built-in Swift modules and one text handler. Keep the core independent of SwiftUI, EventKit, network clients and the wall clock. A renderer needing original content is privileged. Review isolation and authenticated IPC before accepting third-party code. Defer a public plug-in ABI until multiple implementations reveal the shared requirements.

## Plan, review and push

A plan binds a remote and audience to the source revisions, policy and detector versions, destination baseline, publication window and exact proposed output. The [inspector](INSPECTION.md) reads this plan. Routine changes can pass deterministic auto-review under an explicit policy. Unresolved findings require review. Review can narrow an output. Expanding a grant requires a policy change and a new plan.

Recheck the binding immediately before sending. Edits, revocation, expired input or a changed baseline invalidate affected approvals. Never silently rerun detection on new content under an old approval. Keep pending payloads local and protected. Prefer rebuilding an expired plan to retaining originals for convenience.

Track acknowledgments per independently writable artifact when a push partially succeeds. On a timeout, mark delivery unknown and reconcile before retrying. Use destination revisions and idempotent operations where supported. Keep the minimum local baseline needed for comparison. A digest can establish equality but cannot display an old value. Show that limitation in history.

A **pull** initially reads destination status, revisions and acknowledgments for reconciliation. Unexpected changes require a fresh comparison. Defer proposals that would write back to Calendar or another source to a separate acceptance design. Never import a remote edit directly into a source or a disclosure policy.

### Freshness and removal

Publish the covered interval, freshness and expiry alongside the view. A consumer can use the last valid publication while the Mac sleeps. After expiry, report unavailable. Require destination-side expiry where the policy promises offline removal. A schedule on a sleeping Mac cannot provide that guarantee.

Plan removals for cancellations, window rollover and narrower policies. Pausing stops new pushes. Revocation stops further disclosure, then uses the destination's access controls and deletion mechanisms where available. Show outstanding remediation and distinguish confirmed deletion from a request. Copies already taken by readers may persist.

## Control-plane sync

The first version has one local publisher. Offer a [versioned settings backup](TECHNOLOGY.md) in a user-selected folder. A synced copy is a restore input, never another writer. No iCloud entitlement, device registration or coordination service is required.

### Later multi-device option

For multiple active devices, evaluate optional end-to-end encrypted sync through private CloudKit records. Encrypt sensitive configuration on device before upload and synchronize key material separately through iCloud Keychain. [CloudKit encrypted fields](https://developer.apple.com/documentation/cloudkit/ckrecord/encryptedvalues) alone depend on Advanced Data Protection for exclusive user control of keys. [Apple documents Keychain as end-to-end encrypted](https://support.apple.com/en-us/102651) under both protection settings.

Keep source records, pending plans, disclosure history and destination credentials out of configuration sync by default. Minimize visible record metadata. Separate configuration from the device assigned to publish, its local source bindings and its acknowledged remote state. A second Mac receiving settings must not start publishing automatically. Hold conflicting grants for review. Never resolve a conflict by combining permissions.

Open design work includes key recovery and rotation, lost devices, publisher handoff, revocation during offline operation and the maximum age of cached policy allowed for automatic publication.

## Integration experiments

- **Calendar first.** Read through EventKit. Evaluate the gap between OS permission scope and selected calendars. Test with a disposable calendar before considering personal use.
- **Remote readers.** If an existing integration falls short, compare MCP over a published view with a filtered native calendar for a proactive briefing. Measure client behavior, retention, stale data, revocation and sync loops. A direct connection to the original account bypasses Drawbridge.
- **Hosting.** Start with an iCalendar file in a selected folder. Delivery via an existing subscription host or calendar service is independent of the Mac app. A published file needs an explicit audience and retention review. Any custom service belongs in a separate Go project. Document where plaintext is visible, authentication, TLS termination, logs and deletion before selecting a deployment. Configuration encryption does not protect a remote that serves readable content. No Google service is required.
- **Later sources.** Evaluate Photos for an approved album, Mail for delivery windows and Messages for selected commitments. Review access scope, bystander privacy, quoted content and attachments separately for each.
