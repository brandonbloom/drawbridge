# Mac implementation choices

These are build targets and design choices for a proposed app. Verify them in a clean checkout when scaffolding. The implementation sequence is in [PLAN.md](PLAN.md).

## Build and release

- **T101–T109.** Target the development Mac's generation. Use macOS 27.0 for both the app and shared package to support the hosted Xcode 27 runner and SwiftBook renderer, Xcode 27.3 with the macOS 27.3 SDK, Swift 6.4.4 and Swift 6 strict concurrency. Use SwiftPM targets in one repository, XcodeGen for the app project and Mise for tool versions and tasks. Start with the toolchain's swift-format for formatting and linting. Prefer system frameworks and small dependencies.
- **T110–T113.** Use GitHub Actions on GitHub-hosted Macs for public checks. Verify the required SDK and compiler on a clean runner before relying on it. Keep public contributions on synthetic fixtures with read-only repository access and no signing credentials. Document APIs with DocC. Distribute signed, [notarized direct downloads](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) from a separate trusted release workflow. Evaluate Xcode Cloud and App Store Connect for signed builds when useful. Keep account configuration private and use a single uploader. Defer TestFlight and automatic updates.

## CLI-first delivery and plug-ins

Use [Swift Argument Parser](https://github.com/apple/swift-argument-parser) for the primary agent interface. Define every operation as a typed command or query and expose it in the CLI first. The Mac app calls the same Swift handlers directly. Provide readable output, machine-readable results, predictable exit statuses and structured diagnostics. Apply identical authorization, masking, approval binding and audit rules regardless of caller. Do not put secrets in command arguments.

Parity covers inspection, simulation, editing, approvals, publishing, reconciliation, replay and expungement. A visual selection corresponds to a part, revision and region in the CLI. A command needing user presence can request authorized interaction or explain why it is unavailable. Parity grants no extra access to agent shells. Give each feature shared scenario tests for both surfaces. Use [SwiftBook](https://github.com/brandonbloom/SwiftBook) with an exact version pin for the visual states and Swift Testing for the underlying behavior.

Enable App Sandbox for the Mac app from the first build. Test how the signed CLI and app share authorized state and folder access before choosing a privileged interface. Keep development stores isolated. Start with statically linked Swift modules and explicit registration of adapters and capabilities. Defer dynamic plug-ins.

## T202 — who owns application state?

**Q3 proposal.** Use SwiftUI and [Observation](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app) with AppKit where the editor needs it. The native window displays a plan and owns transient interaction state. Policy and publication decisions live in testable Swift modules.

| Owner | Examples | Lifetime |
| --- | --- | --- |
| Window model on the main actor | Selection, comparison stages, reveal state, unsaved policy draft | One window |
| Application services | Configured sources, remote definitions, task coordination | Shared within the app |
| Domain and policy functions | Input snapshot, decisions, proposed output | One immutable evaluation |
| Publisher actor | Active operation, cancellation, result reconciliation | Serialized per destination |
| Local store | Committed policies, approved revisions, receipts | Survives restart |

For example, editing a detector starts a simulation on a captured revision. A later edit supersedes it. The window accepts only the newest result. Closing the window cancels the preview. A separately approved push can continue under the publisher's ownership. Another window reviewing an older plan must revalidate before it sends. Persist a pending operation before sending so a restart can reconcile an unknown outcome.

Observation handles view updates. Explicit commands and immutable results make domain behavior testable without launching SwiftUI. Inject dependencies through initializers, use structured concurrency and typed domain errors. A reducer such as The Composable Architecture would formalize actions, transitions and cancellation across features. Reconsider that dependency if coordinating multiple windows and effects becomes hard to test. Avoid inventing a global store for the first slice.

| Approach | Strength | Cost for Drawbridge |
| --- | --- | --- |
| Observation and explicit services | Native bindings, local window state and a small dependency surface | Observation does not enforce legal transitions or cancel stale tasks. Model these explicitly. |
| App-wide reducer architecture such as TCA | One action stream makes UI effects, cancellation and navigation easy to exercise in tests | Adds a framework and action plumbing to each feature. The CLI still needs the same domain operations independent of views. |
| Explicit state machines for critical workflows | Exhaustive transitions for approval, timeout, retry and conflict | Modeling every selection and sheet this way adds work with little benefit. |

Combine the first and third approaches. Keep ordinary view interactions local and use a pure transition function for publication. The publisher persists intent, performs I/O and feeds observations back to the transition function. Test delayed acknowledgments without a window or network. A Swift actor serializes access within one process only. Use transactional claims and revision checks in the store for concurrent CLI and app actions, and remote preconditions for external collaborators. Never hold a database transaction open across a network call.

## T305 — preferences, configuration and recovery

| State | Proposed home | Backup behavior |
| --- | --- | --- |
| Non-sensitive UI choices such as sidebar visibility | [UserDefaults](https://developer.apple.com/documentation/foundation/userdefaults) and AppStorage | Disposable |
| Versioned policies, profiles, detector definitions and remote settings | App-owned configuration under Application Support | Explicit encrypted configuration snapshot |
| Publisher baseline, in-flight state, receipts and migrations | Local SQLite store | Exclude from configuration backup |
| Credentials, encryption and fingerprint keys | Keychain | Separate recovery decision |

Use native settings controls throughout. Keep the preferences domain free of personal content and permissions. Use [GRDB](https://github.com/groue/GRDB.swift) with explicit SQLite migrations and Codable configuration. Keep database types behind the store boundary. Choose the configuration encoding at the persistence milestone. Test actual sandbox access, concurrent opens, crash recovery and encryption requirements before committing private data. Keep the mutable database local. For a cheap backup, write a complete versioned encrypted snapshot atomically to a chosen folder. The user may already sync that folder. Retain older generations and test restore.

Restore into a draft, validate it, show policy differences and require source and credential rebinding before publishing. Restoring settings grants no authority to publish. Document which key is needed for recovery. A snapshot protected solely by a key on the same Mac cannot recover from loss of that Mac. Decide on independent key recovery before promising disaster recovery. No live file merging or automatic import.

## Other defaults

- Use CryptoKit, scoped HMACs and Keychain storage. Keep privileged interfaces narrow and authenticate callers. See [security requirements](SECURITY.md).
- Use controllable time and identifiers, disposable stores, simulated transports and XCUITest for key workflows. Use Instruments and signposts with safe metadata.
- Start with text. Leave the editor implementation and regex engine to focused experiments. Use Vision as the first image candidate. Adopt [Universal Feedback Bus](https://ufb.brandonbloom.name) when ready.
- **T901–T914.** No runtime hosting dependency. Use a folder or an existing calendar service. If a custom server becomes necessary, build it independently in Go against a documented contract. Cloudflare is an option for that separate project.
