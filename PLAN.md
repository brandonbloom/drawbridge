# Plan

Each milestone is a proposal. Start with a design discussion before choosing a deployment, plug-in ABI or storage format.

## 1. Walk through two clients

Sketch a Mac permission screen, an agent's answer and the user's view of the disclosure. Use a local scheduling assistant and a remote daily briefing. Decide what the user grants once, what needs review and what should always be withheld. Include revocation and the Mac being offline. Choose the minimum useful calendar answer.

## 2. Prove the boundary with invented data

Build a Swift test harness with a fake clock, synthetic calendar and two simulated grants. No OS permissions or network needed. Make the following checks executable.

- Changing only a hidden title, note, URL or attendee leaves availability, errors and receipts unchanged. Insert unique markers and check all output channels.
- A hostile invitation cannot add fields, trigger another operation or change the caller's grant.
- Cover overlapping events, all-day events, daylight saving transitions, canceled occurrences and recurring exceptions. Stale data never produces a confident free slot.
- An unauthorized client cannot probe hidden calendars. Revoke access while a request is in flight and check again before releasing the answer.
- A missing model produces a safe answer. Measure unwanted disclosures and lost utility separately before allowing richer results.

## 3. Try a local Mac app

Use a disposable calendar and one local MCP client. Exercise permission denial, restart, account changes and disappearing calendars. Compare the actual answer with the permission screen. Check what appears in logs and crash diagnostics. Decide whether the utility justifies real data access.

## 4. Evaluate remote clients

Use synthetic data to compare MCP across clients with a native integration for one common workflow. Test what runs proactively, whether client identity survives a shared gateway, and what persists after disconnect. Compare Cloudflare relay options, offline behavior and deletion guarantees. Decide whether any sync is necessary.

## 5. Expand one source at a time

Review an additional source's threat model before generalizing the plug-in interface. Evaluate writes separately, including confirmation, duplicate requests and unintended notifications.
