# Drawbridge

Drawbridge is a proposed native Mac app that lets AI agents ask questions about your personal data. You choose what each client can learn. The Mac applies those rules before an answer leaves the device.

**Design stage.** There is no executable, hosted service or installation step yet.

## A calendar example

An assistant asks, “Can I fit a 45-minute call between 1 and 4?” A calendar plug-in reads two overlapping invitations on the Mac. One contains a private address, a door code and a note from the organizer.

| Client permission | Example answer |
| --- | --- |
| Availability | 1–2 and 3–4 are free |
| Agenda with approved categories | 2–3 is a personal appointment |
| No calendar access | Request denied |

The assistant can schedule around both events without receiving their titles, the number of invitations or the organizer's note. Scheduling here means suggesting a time. The first tools would be read-only.

## Direction

- Build in Swift. Start with Calendar through EventKit. Explore Photos, Mail and Messages independently.
- Separate source plug-ins from client integrations. A new client should reuse the same local privacy rules.
- Support local use without a cloud account. Begin with MCP for agents. Consider native integrations where they provide a concrete benefit.
- Explore on-device classification, reviewable disclosure history and optional sync. Each needs its own privacy evaluation.

Read the [design and open questions](DESIGN.md), [milestones](PLAN.md) and [security guidance](SECURITY.md). Use invented examples in public discussions.
