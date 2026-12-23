# Synchronization and history

**Q9 and Q10 · Proposal for discussion.** Start with one Mac and assume other people, providers and delayed jobs can change the destination. No custom server or shared clock is required.

## Q9 — a map of published artifacts

Use a logical key space per remote and audience. A key names a unit the destination can independently replace or remove. The desired value is an approved byte sequence and its media type, or an explicit removal. Missing input means unknown unless the domain can establish complete coverage. Keys should be opaque and stable within their scope. Changing a title should not rename an artifact. Never reuse a source identifier across audiences.

A source record, a reviewable change and a writable artifact have different jobs. One event can affect a whole availability feed. One series can contain many occurrences. Let the domain choose the mapping and explain the diff. Leave any native resource names and tokens to the adapter.

| Destination | Logical key and value | Evidence and limits |
| --- | --- | --- |
| Discard | Any key and bytes | Simulated outcomes in a separate scope. No stored remote value. |
| Local or synced folder | Managed relative name → file | A local replacement can succeed before replication. Read back managed files, detect conflict copies and preserve unrelated files. Local rename alone cannot exclude another writer. |
| iCalendar subscription | One feed key → complete .ics document | Replace one validated snapshot at its origin. Subscriber caches can lag. No per-event acknowledgment or guaranteed recall. |
| CalDAV | Resource key → calendar object, potentially including recurrence exceptions | Use resource validators for conditional writes. Rescan on an invalid collection cursor. Expect independent resource outcomes. |
| Object store | Object key → bytes | Use conditional writes or version IDs where supported. A versioned manifest helps only when readers understand it. |
| Append-only destination | Unique operation key → message | Treat as a separate delivery capability. Refuse mirroring if updates, verification or removals are required and unavailable. |

For CalDAV, see [calendar resources and entity tags](https://www.rfc-editor.org/rfc/rfc4791) and [optional WebDAV collection synchronization](https://www.rfc-editor.org/rfc/rfc6578). A cursor tracks enumeration, a validator guards a particular resource and a digest compares content. None substitutes for all three.

### Local evidence

Store local metadata separately from published bytes. No visible sidecar files are required.

| Fact | Minimum information |
| --- | --- |
| Intent | Scope, key, operation ID, parent revision, desired digest or removal, approved plan and policy revision |
| Observation | Key, scoped remote validator if available, observed digest or absence, coverage and provenance |
| Attempt | Operation ID, expected remote version, attempt ID, outcome and any returned validator |
| Common baseline | Last mutually established revision, local digest, remote validator and optional merge base |
| Conflict | Divergent revisions, evidence still needed and eventual resolution |

Use durable IDs for retries and deduplication. Local timestamps explain when something was seen. They do not order independent edits. Treat validators as opaque. If a provider rewrites content, require an explicit domain comparison and revalidation before treating different bytes as equivalent. Preserve unresolved alternatives rather than guessing an order. A future protocol under our control could carry parent links between writers. External providers need not preserve them.

### What can converge without coordination?

[CALM](https://arxiv.org/abs/1901.01930) suggests a useful test. Can learning one more fact invalidate the conclusion? Evidence that a particular operation was accepted stays true even when another writer later replaces it. Merge deduplicated evidence in any order. Derive a revisable view of the remote from it. Compact old evidence only when a checkpoint preserves what future reconciliation needs.

“This artifact is still there,” “nothing occupies this interval” and “this approval is still valid” can all become false. Require appropriate evidence at the point of use. Check source completeness, current local authorization and destination preconditions separately. Eventual repair cannot undo a disclosure. Never rely on later convergence to make an unsafe intermediate publication acceptable.

### Conflict policy belongs to each remote

The integration defines the supported choices, their versioned settings and validation. Each remote saves its own selection. Two remotes using the same folder adapter can behave differently. The engine treats provider settings as opaque but requires a common explanation of the proposed effect, affected keys, destructive changes, preconditions and unresolved risks. Both CLI and inspector show that explanation before approval.

For example, a shared folder might preserve an external edit and propose a sibling file. A dedicated feed might allow replacing a changed file at one managed path. A CalDAV adapter might fetch the conflicting resource and ask the calendar domain for a merge proposal. These are integration choices. The engine need not understand filenames or recurrence rules.

Resolve into a plan, never a hidden write. Pass merged content through projection, scrubbing and validation again. Bind the conflict policy revision and observed destination state to approval. A missing strategy, invalid setting or unsupported precondition holds the affected key for review. Authority to replace a managed artifact never extends to unrelated keys or wider disclosure.

### Reconcile each managed key

Use these conservative defaults in the absence of a more specific supported conflict policy.

Compare desired **D** and observed **R** against the last shared base **B**, including explicit deletions. An incomplete listing or missing base is a separate state.

| Evidence | Default action |
| --- | --- |
| D and R agree | Record convergence. Equality alone does not attribute the write to us. |
| Only D changed | Revalidate the plan and conditionally apply the change. |
| Only R changed | Surface an external edit. Preserve it pending a decision. Never write it into the original source automatically. |
| Both changed differently, including edit versus delete | Hold this key and expose the alternatives. A domain may propose a merge through normal policy and review. |
| No base and an unfamiliar resource exists | Require explicit adoption or choose a fresh key. |
| Lost acknowledgment or uncertain coverage | Read back or rescan. Leave unknown if evidence is unavailable. Never infer deletion by timeout. |

A locally serialized writer cannot prevent remote races. Without conditional writes, offer explicitly managed single-writer export or write a fresh candidate for human reconciliation. Do not promise safe unattended replacement of collaboratively edited files. For a privacy withdrawal, stop new publication immediately and prioritize revocation or cleanup. Report unresolved remote exposure even if a conflict blocks safe deletion.

**Example.** A feed starts at A. Drawbridge sends B, the reply times out, a collaborator writes C, then the acknowledgment for B arrives. Record that B was accepted. Do not replace the observation of C with B. If order cannot be established, re-read. Never blindly retry B over C. If another key succeeded independently, keep its progress.

### Atomicity is a capability

Each adapter declares readback, completeness, conditional create/replace/delete, atomic scope, retry identity and expiry support. Plan per key by default. A batch is a convenience. It confers no transaction guarantee. If intermediate combinations would be unsafe, encode one artifact, use a supported atomic operation, or decline the plan. For example, publish merged availability as a complete feed instead of deleting an old busy interval before adding its replacement.

**First test harness:** Deliver duplicated, delayed and reordered observations and acknowledgments against a scripted destination. Include a crash between send and receipt, a remote edit, a stale cursor, partial completion and delete versus update. Equivalent evidence must yield equivalent decisions or a request for fresh evidence. Test the same transitions from the CLI and Mac app.

## Q10 — bounded history and expungement

Keep enough history to inspect past redaction decisions by default. Separate it from synchronization state and routine diagnostics. Keep private originals at the source. Protect local digests, identifiers and metadata as sensitive.

| Layer | Proposed default |
| --- | --- |
| Live reconciliation | One compact baseline per managed key, outstanding operations, unresolved conflicts and necessary deletion markers. Retain while required. |
| Review and merge | Keep the latest approved sanitized base locally encrypted where exact comparison is needed. Expose when only a digest survives. |
| Redaction review | Retain encrypted local decision records and the corresponding scrubbed views for 30 days by default, subject to a size budget. Share identical revisions across reviews within a scope. |
| Older history | Thin remaining decision metadata exponentially. Longer retention of scrubbed content requires explicit configuration. |
| Routine logs, traces and receipt details | 30 days maximum, configurable shorter, with a size cap. Remove payloads and private values at collection time. |
| Pending plans | Invalidate stale approvals and discard unneeded payloads promptly. |

### Reviewing a past decision

For each reviewed plan and publication attempt, retain the remote, artifact revision, affected part, action, reason, policy and detector versions, manual or automatic origin, and the output region when one exists. Preserve the decision explanation as evaluated. Link to the protected scrubbed revision and record approval and delivery separately. Record an omission without its original value. Keep this history local and outside ordinary logs, configuration backups and agent exports.

For example, an inspector can show that `Flight UA123 · Confirmation •••` was the approved title, highlight the replacement, explain which rule caused it and report whether the destination acknowledged the push. It can still do this after the event or rule changes. It cannot establish whether the hidden code was a false positive from the masked result alone. For deliberate local review, reopen the source only if its revision matches. Otherwise report that the original is unavailable. Never substitute today's event or rules for historical evidence.

Preserve every review within the recent window while the budget allows. Show gaps when data expires or is expunged. A surviving metadata entry can explain an action even when its exact rendered result is gone.

**Candidate thinning rule.** For metadata outside the full review window, retain the eight newest eligible revisions and one representative per doubling of age from the end of the window (30–60 and 60–120 days by default). Stop at 120 days. Apply the age ceiling to the newest eight too. Enforce a store-wide byte budget, dropping optional history first. Use local recording time for thinning only. Test sparse and bursty keys with a fake clock. Storage for active keys and unresolved conflicts is separate. If required state exceeds its budget, pause affected work and request reconciliation.

Keep a deletion marker until relevant lagging observations can no longer resurrect an item. If that cannot be proven, require a new baseline and reject stale operations from the old generation before forgetting it. Never trim a live merge base by age alone.

### Expunge after a leak

Expose the same scoped preview and execution operations in the CLI and inspector. Select a remote, key, incident or time range. Avoid requiring a leaked value in an argument.

1. Pause affected work, invalidate pending approvals and prevent stale jobs or restores from republishing the data.
2. Preview affected payloads, history, logs, traces, indexes, caches, temporary files, captures and managed backup generations. Distinguish local cleanup from remote requests.
3. Delete selected content and derived copies. If required evidence is removed, mark the affected keys as needing a fresh baseline. Keep only a content-free suppression marker if permitted. Otherwise disconnect and require explicit re-enrollment.
4. Report verified local results, remote deletion acknowledgments and remaining unknowns separately. Address database journals, snapshots and recoverable backups in the storage design. Logical deletion alone cannot guarantee physical erasure or recall of a subscriber's copy. Rotate exposed credentials at their issuer.

Open choices include the review window, byte budget and whether a separate, explicitly authorized capture of original spans would ever be justified for false-positive analysis.
