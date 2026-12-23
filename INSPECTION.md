# Inspecting a publication on the Mac

The main interaction is reading a document with masks and annotations. A compact pipeline shows where each change happened. Selecting a stage changes the view. The pipeline has no editable graph or wiring.

## Walkthrough

Choose **Dot → Pending changes** and select an invitation. The center column presents the projected fields in reading order. The right inspector follows the selection. All examples here are fictional.

```text
 Drawbridge          Dot / Pending changes                   Plan   Review

 Source ── Projection ── Detection ── Redaction ── Validation ── Push
                             1 match     ▲             Passed     Pending

 Changes          │ Original   [Annotated]   Masked   Compare │ Decision
                  │                                           │
 + Flight UA123   │ TITLE                                     │ Booking reference
 ~ Dinner         │ Flight UA123 · Confirmation ██████        │ travel.confirmation
 − Practice       │                             └─ Mask       │
                  │ WHEN                                      │ Title allowed
                  │ 2–3 PM                                    │ Code masked
                  │                                           │
                  │ NOTES                                     │ Inspect rule
                  │ Excluded by policy                        │ Try alternative…
                  │                                           │
                  │ ‹  1 of 1 finding  ›                      │
```

1. Select the mask to see the matching detector, version, applicable calendar policy, action and review state. Follow the rule to its [workbench](RULES.md).
2. Choose **Masked** to see the actual destination content, including the fixed replacement `•••`. Excluded notes disappear. The editor's visual highlights and placeholder labels are local UI.
3. Choose **Compare** and switch from source versus proposed to last acknowledged versus proposed. If the earlier value was never retained, identify changed fields and show that the old value is unavailable.
4. Try a policy change in a disposable simulation. Show what would become newly visible across the whole selection. Saving a changed policy invalidates affected plans. Simulation never pushes.
5. Review the exact proposed changes. Show pending, attempted, acknowledged and uncertain delivery separately. A click on a stage must never trigger a send.

## Editor behavior

| Mode | What the user sees |
| --- | --- |
| Original | Source fields with deliberate, temporary reveal in an authorized local session |
| Annotated | Masks, permitted findings, replacements, excluded fields and unresolved decisions |
| Masked | Final scrubbed content as encoded for the recipient |
| Compare | Two selected stages with synchronized navigation and a list of differences |

Keep the selected part and finding across modes. Use explicit labels, keyboard navigation and accessible descriptions alongside color. Concealed values must stay out of copy, accessibility labels, search snippets, tooltips and previews. Avoid revealing excluded field lengths. Source reveal must not cause hidden values to enter the plan or logs.

Select text to propose a mask, create a detector, register a secret or make a test case. Show scope and lifetime before saving. Production selections remain private. Route test-case creation through the [reproduction workflow](SECURITY.md#reproduction-bundles).

### Where a mask belongs

Bind annotations to a part, its exact revision and a region in the original content. Preserve the detector, reason, action and manual or automatic origin. Define one range convention at the text handler boundary and test conversion to Swift and editor indices with emoji, combining characters and repeated substrings. Map findings back to original text before composing masks. Resolve overlaps without exposing any protected span.

For the first implementation, propose keeping manual edits scoped to the reviewed revision. When an edit invalidates a manual mask, hold the affected record for review. Never silently drop the mask or apply old offsets to a new string. Whether to carry manual decisions across edits, recurring events or remotes remains open.

### Beyond text

Text is the only v0 content handler. For v1, pair a selectable image canvas with a metadata review. Apply EXIF orientation to the pixels before OCR and region selection so the mask covers the same pixels in the final export. Render permanent redactions into a fresh, single image.

Default to dropping all source metadata, including EXIF, GPS, maker notes, IPTC and XMP. Show field names and actions in the inspector and CLI, such as “GPS coordinates removed” or “Orientation applied”. Keep stripped values out of logs and receipts. Allow only explicitly approved output properties generated during encoding. Exclude source thumbnails, embedded previews, originals and sidecars. Reopen the exact proposed bytes for preview and validation. Hold publication if the result cannot be fully inspected.

Defer multi-page documents, audio and video until a concrete use case requires them.

## Other views

- **Overview and menu bar** show freshness, pending reviews, failures and pause controls. Keep personal titles and destination details out of notifications by default.
- **Sources and remotes** show selection, policy, schedule, coverage, expiry and last acknowledgment. A remote's diff groups additions, changes and removals and calls out expanded disclosure.
- **Policies and detectors** preview effects against the same input under two policy versions. Show which additional fields would be released before saving.
- **Activity** presents operational events. A collapsible pane shows the selected record's decision trace, including suppressed findings and validation failures, within the authorized session.
- **Redaction history** opens the retained scrubbed revision with the decisions recorded at the time. Show when the original is unavailable, a review was never sent or only metadata remains. See [historical review](SYNC.md#reviewing-a-past-decision).
- **Disclosure history** answers which remote received which fields, when and under what policy. Identify the evidence available. A push acknowledgment does not establish which reader saw a record.
- **Reproduction documents** reuse the editor and decision inspector in an isolated, offline window. Show the data classification prominently. Rerun, compare and export a test without credentials, live adapters or publishing controls.
