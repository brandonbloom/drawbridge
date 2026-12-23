# From a disclosure policy to a push

A policy answers three questions. Which records are in scope? What can this audience learn from them? Which changes can leave without another decision? A detector only reports a finding. The policy supplies its meaning for this publication.

## One source, two outcomes

A fictional personal calendar contains a 2–3 PM event titled `Flight UA123 · Confirmation X7K2PQ`. The notes contain a door code. A second event overlaps it. A work calendar is outside both grants.

| Decision | Availability remote | Briefing remote |
| --- | --- | --- |
| Select (C01) | Personal calendar, 1–4 PM | Personal calendar, today |
| Project (C02) | Occupied intervals, merged | Start, end and title of each event |
| Apply profile (C03) | No text fields | Mask booking references and registered secrets |
| Result for the flight | Contributes to one busy interval | 2–3 PM · Flight UA123 · Confirmation ••• |
| Withhold | Titles, identities, event count and notes | Notes, attendees, links and location |

The availability audience gets the complement of the merged intervals. It cannot tell how many events produced them. The briefing audience can distinguish events. Restricting the projection **before** detection keeps a private note from causing even a review badge or a changed timestamp on the availability remote.

For a single text file, the projection is simply its body. The same profile can scrub the body. File names, paths, dates and extended attributes need separate disclosure decisions. Use an opaque output name by default. A byte-for-byte copy in a synthetic transport test grants no permission to publish arbitrary files.

## How decisions compose

The proposed first rule is **explicit grants, then restrictions**. Avoid an ordered list where moving a rule can silently restore data.

1. Choose a scope and a versioned policy for the remote. Account exclusions and source boundaries apply first. Unrecognized fields stay out. Conflicting grants hold the record for review.
2. The domain selects its view and provides only permitted parts. A profile supplies reusable detectors and actions. A calendar can require stricter handling than the remote's general profile. Combine applicable restrictions. Relaxing one requires reviewing the policy that imposed it.
3. Resolve findings on the original revision (C04–C05). Omission removes the field. Merge overlapping masks before replacing text, use a fixed replacement and preserve disjoint text. A permission to keep a span cannot defeat a required mask. Hold ambiguous transformations or incomplete required scans.
4. Manual masks (C06) can restrict the proposed result further. A changed revision invalidates old ranges. Hold for re-review until a safe way to carry decisions across edits exists (C07).
5. Validate the final encoded artifact (C10). Check the allowed schema, metadata, required actions and actual serialized values. If a required field cannot be emitted safely, hold the affected publication unit. Never substitute the original on error.

The decision trace links each outcome to the responsible source selection, grant, profile version, finding and action. The [inspector](INSPECTION.md) reads those decisions. It does not reimplement policy.

## What gets approved

Compare the candidate against the last acknowledged view. Also compare old and new policies on **the same frozen input** (C11). These diffs answer different questions. A changed flight time is a data change. Allowing locations can expand disclosure even on a day when no event has a location.

| Situation | Proposed response |
| --- | --- |
| Routine change within a previously approved policy | Allow deterministic auto-review if enabled (C08) |
| First publication, added audience, expanded scope or weaker masking | Require explicit review of the grant and proposed changes |
| Uncertain finding | Let the reviewer add a mask, omit the item or defer |
| Required check fails or an excluded field appears in output | Block sending, fix the cause and replan |
| Event, policy, encoder, target or baseline changes after approval | Invalidate affected approvals and compare again |
| Source refresh incomplete | Retain the acknowledged baseline and show unavailable coverage |

Optional on-device review (C09) can add restrictions or ask for review. It cannot authorize a wider view. Delay it until deterministic behavior has an evaluation corpus.

Review the smallest independently publishable unit. For an aggregate calendar file, excluding an event can itself remove a previously published event or falsely imply free time. Show the resulting whole-file diff and approve the rebuilt artifact. Hold the entire view if coverage cannot be established. An unresolved record is never an implicit deletion.

## Tests that distinguish the layers

- Replace the booking code with another detected code. The masked title stays identical. A local revision may invalidate a pending plan, but the remote should receive no change solely because the hidden code changed.
- Move the same event to an excluded calendar. Distinguish confirmed removal from loss of permission to read the original calendar.
- Add a manual mask over part of an automatic one. Preserve the union. Edit the title and verify that the old offsets cannot be reused.
- Change an encoder to add a description, a source identifier or an alarm. Reject the candidate before the destination sees bytes.
- Disable the booking detector in simulation. Explain which titles become visible without changing the saved policy or sending anything.

Open decisions include how users express exceptions to reusable profiles, how long approvals remain valid and when manual masks may safely follow edits.
