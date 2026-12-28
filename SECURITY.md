# Security and privacy

The development build accepts only built-in fictional samples. It has no production adapters and has not been audited. Fixture receipts and exports are unencrypted. Never use them for personal data.

Use [private vulnerability reporting](https://github.com/brandonbloom/drawbridge/security/advisories/new) for security issues. Give reproduction steps using fictional data. Never send live credentials or personal records.

Use invented fixtures in code, tests, documentation, screenshots and issues. Keep local configuration, account identifiers, database exports, event payloads and deployment details outside this repository. Review the entire staged diff and commit metadata before publishing. Run a local secret scan such as `gitleaks git --staged --redact`. GitHub secret scanning and push protection cover supported patterns and can miss private content.

If a credential leaks, revoke or rotate it immediately. Stop further publication, notify the maintainer privately and coordinate removal from history and artifacts. Deleting the latest copy cannot revoke access or erase existing clones.

## Proposed production boundary

These are design requirements for the first real-data integration. They describe safeguards to build and test. The [coding-agent check](#coding-agents) exists as a library. No other production guard exists in this repository, and no command here opens real data.

| Environment | Data | Allowed destinations |
| --- | --- | --- |
| Development and CI | Invented fixtures, fake credentials and deterministic clocks | Disposable local simulations |
| Private testing | Deliberately selected records in an isolated account or calendar | Explicitly configured test destinations |
| Production | Authorized live sources, credentials and private history | Approved remotes only |

Apply real-data safeguards to private testing as well as production. Use distinct app identities, containers, Keychain groups, iCloud containers and OS permissions. A checkout must build and run without access to installed state. Keep live adapters and credentials out of the fixture runner. Limit privileged operations to authorized signed components and validate callers at each privileged interface. A production app launched outside a shell cannot infer who requested an operation from its own environment alone.

### Coding agents

Default to synthetic state. Before opening sensitive storage, resolving credentials, requesting source permissions or sending data, refuse real-data operations in a detected agent environment. Include read-only diagnostics, private bundles and helper entry points. Report the kind of signal and offer synthetic replay. Never print environment values. Provide no force flag, interactive bypass or environment override.

Maintain a small, tested list of signals. Start with Codex markers such as `CODEX_SHELL=1`, `CODEX_THREAD_ID` and `CODEX_SANDBOX`, [Claude Code markers](https://code.claude.com/docs/en/env-vars) such as `CLAUDECODE=1` and `CLAUDE_CODE_SESSION_ID`, and [cross-agent conventions](https://huggingface.co/docs/hub/en/agents-overview) such as `AI_AGENT` and `AGENT`. Account for ambiguous markers and document false positives.

[DrawbridgeKit](README.md#drawbridgekit) implements this check. The [marker list](Sources/DrawbridgeKit/AgentCheck.swift) is the source of truth. The check looks only at variable names, so a marker set to `0` or an empty string still refuses. Known false positives:

- `AGENT` and `AI_AGENT` are generic names that an unrelated tool or CI system may set.
- Some editors set agent markers in their integrated terminals, including when a person is typing. Use a separate terminal for real data.
- A process started from an agent's shell keeps its markers after the agent exits.

These checks prevent accidents. A missing marker proves nothing about the caller. Test independent access controls with missing markers, indirect app launches, helper processes and copied files. Keep production data encrypted and bind its classification to the artifact. Moving or renaming a file cannot downgrade it. Reject unclassified or tampered bundles in the development runner.

Coding agents working on Drawbridge should use invented fixtures and reviewed, agent-safe reproductions only. Never bypass a refusal, clear markers to gain access, open production stores directly or use another process to retrieve private data.

## Logging and history

| Surface | Minimum useful information | Avoid by default |
| --- | --- | --- |
| Operational log | Component, event code, duration, scoped correlation ID | Raw records, paths, credentials, arbitrary error strings |
| Decision trace | Stage, policy version, field action and reason | Matched text, prompts, stable source identifiers |
| Disclosure receipt | Remote, time, policy version, released fields and acknowledgment state | Exact payload or an assertion that a reader viewed it |
| Configuration history | Version, changed settings and scope | Plaintext secrets, private examples and keys |
| Debug capture | Explicitly selected inputs needed for replay | Automatic collection or upload |

Use typed diagnostic events and allowlisted fields. Keep counts, timing, detector names and identifiers private when they reveal sensitive facts. Separate retention, deletion, backup and export controls for each surface. Keep a bounded, encrypted local history of scrubbed views and redaction decisions for review. Original spans and complete wire captures stay out of this history by default. A metadata receipt alone cannot recreate a payload.

Record preparation, send attempt, acknowledgment, failure and uncertain delivery distinctly. Decide which failures block a push when required history cannot be recorded. Never turn a lost acknowledgment into a claim of success.

See the [retention and expungement proposal](SYNC.md) for age limits, protected reconciliation state, and cleanup after a leak.

## Reproduction bundles

A bundle contains a versioned manifest, minimal fixture inputs, relevant policy, simulated remote baseline, fixed clock, expected behavior and observed decisions. No live credentials, executable rules or remote connections. Treat imported content as untrusted. Bound parsing and reject external references.

1. Prefer a synthetic reconstruction. If necessary, replace private values locally while preserving relevant structure and relationships.
2. Replay offline and verify the original failure still occurs. Report loss of reproducibility explicitly.
3. Scan every exported part, including filenames, metadata, rules and traces. Preview the exact export for human review. A passing detector alone cannot certify safety.
4. Create a separate agent-safe artifact only after review. Keep private captures protected, including copies outside the app. Never commit a real capture.

Plan to adopt [Universal Feedback Bus](https://ufb.brandonbloom.name) when ready. Treat sending feedback as a separate disclosure. Start with user-authored text and explicitly reviewed diagnostics. Preview the destination and exact contents, including any screenshot or attachment. Never attach production captures automatically. Keep offline reproduction independent of feedback delivery and retain private vulnerability reporting for security issues.
