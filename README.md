# Drawbridge

Drawbridge is a native Swift app and CLI for Mac. Review what a destination would receive, inspect the masking decisions and approve the exact proposed output.

**Fixture-only development build.** Three fictional text samples, one booking-reference detector and two local destinations are implemented. No live data sources, hosted service, remote accounts or production permissions are connected.

Drawbridge uses [StableVer](https://github.com/brandonbloom/StableVer). The 0.x series is **alpha**. All features, CLI commands, configuration, storage formats and plug-in interfaces may change without notice. The project uses the [MIT license](LICENSE).

## Try it

Use macOS 27.0 or later, Xcode 27.3 with Swift 6.4 and Mise. Review the project tasks before trusting them. With Mise activated in the checkout, run these commands.

```sh
mise install
mise run ci
mise run dev
```

In **Drawbridge Dev**, select Flight, switch to Compare and choose Approve Simulation. The History toolbar button shows the receipt. Switching to Folder prepares an independent export. Use `mise run stories` to check the SwiftBook preview and `mise run render` to render both appearances.

### CLI walkthrough

```sh
drawbridge samples
drawbridge plan --example flight --remote discard
drawbridge push --example flight --remote discard --approve "<digest>"
drawbridge history --json
```

Replace `<digest>` with the approval printed by the plan after checking the masked text. Repeating the plan shows `unchanged`. Try `--example delayed` for an update. Use `--remote folder` on both commands for a local file. The CLI supports `--json` and reports stale approvals with exit status 3. Pass the same `--workspace` UUID to plan, push and history for a separate temporary run.

The app and CLI share execution code and have separate development stores. Each keeps a SQLite database under its own Application Support directory in `Drawbridge Fixtures/default`. Discard keeps a simulated receipt. Folder writes content-addressed text files under `Exports` and refuses to replace different contents. These are snapshots of one sample stream per destination. Older files and receipts remain on disk. The history view displays the most recent 100 receipts.

## Planned Calendar example

Imagine a 2–3 PM invitation titled `Flight UA123 · Confirmation X7K2PQ`. The notes contain an address and a door code. You configure two destinations, called *remotes*.

| Remote | What the Mac publishes |
| --- | --- |
| Availability | Free intervals from 1–2 and 3–4 PM within the selected window |
| Dot briefing | 2–3 PM · Flight UA123 · Confirmation ••• |

The availability view merges overlapping appointments. The briefing permits titles, masks the booking reference and omits notes. Neither client can ask the Mac to fetch the missing details. The inspector can explain each decision using the same plan that drives the push.

## Design guide

- [System design](DESIGN.md) covers remotes, push and pull, control-plane sync and source integrations.
- [Disclosure policies](POLICY.md) explain how permissions, masks and review compose.
- [Synchronization and history](SYNC.md) proposes how to handle conflicting edits, retention and expungement.
- [Mac inspector](INSPECTION.md) walks through the annotated editor, pipeline, change review and debugging.
- [Detection rules](RULES.md) describe the secret registry, rule language and workbench.
- [Security and privacy](SECURITY.md) covers production isolation, coding agents and diagnostic exports.
- [Mac implementation choices](TECHNOLOGY.md) cover tooling, app state and configuration backup.
- [Implementation plan](PLAN.md) defines milestones and the checks required before using real data.

The first useful integration is Calendar and text on a single Mac. A disposable file-to-folder exercise tests the push engine first. Local operation needs no cloud account. Use invented data in public discussions, examples and bug reports.
