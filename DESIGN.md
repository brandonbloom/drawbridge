# What can a client learn?

This is a design proposal. The first decision is what a person is willing to disclose for a useful task. That decision determines the tools, data structures and permissions.

## One request

1. A client adapter authenticates the caller. Bind a grant to the person, client, operation, permitted sources and output fields. A client name supplied in a prompt cannot establish identity.
2. The broker checks the grant, requested interval and query budget. Reject unknown operations and ambiguous identities before reading a source.
3. A source plug-in performs a narrow local query. For availability, project events into occupied intervals and merge overlaps. Distinguish unavailable or stale data from an empty schedule.
4. Local policy constructs an answer from permitted fields. A separate output check validates the result against the grant, including errors and metadata.
5. The adapter serializes the approved answer. Record only the disclosure information the user has agreed to retain.

Try the same request through two clients. Revoking one grant should leave the other usable. If a gateway identifies only the person, give every indistinguishable client the same minimal access or require separate authorization.

## Plug-ins and trust

Start with built-in Swift adapters behind small interfaces. Define capabilities, permission needs, freshness, error handling and a synthetic test source before committing to a public SDK. A plug-in loaded in the app process can exercise that process's privileges. Evaluate signed, sandboxed helpers with authenticated IPC before loading third-party code. Keep network handling separate from broad OS permissions.

| Source | First useful operation | Main question |
| --- | --- | --- |
| Calendar | Find free intervals on selected calendars | EventKit requires full access to read. Can a dedicated account limit the source itself? |
| Photos | Find matches in an approved album | Could an image, face, caption, OCR result or location identify someone? |
| Mail | Extract a delivery window | How do we handle quoted threads, tracking URLs and attachments? |
| Messages | Summarize commitments in selected conversations | Is there an acceptable access path given other people's privacy and the scope of disk access? |

## Inference and redaction

Start with deterministic projections. For richer answers, compare a rule-based baseline with Apple Foundation Models running explicitly on device. Use a small set of approved labels, no tools and no remote fallback. Keep source text separate from instructions. Treat model output as untrusted. A label can itself reveal a diagnosis or relationship. Only expose categories the person has authorized. Fall back to availability on uncertainty, invalid output, refusal or model unavailability when that operation is allowed.

Check indirect disclosures. A search that matches a hidden title, a stable identifier, a precise result count or repeated narrow queries can reveal a secret without returning the original text. Limit precision, query ranges and repetition. Treat prompts, errors, analytics and crash reports as potential disclosure paths.

## Remote access and sync

A local client should work offline with available local data. For remote MCP, evaluate an outbound connection via Cloudflare with authorization checked again on the Mac. Document where TLS terminates, what intermediaries can read and what gets logged. Compare live queries with syncing a minimal, expiring view for use while the Mac sleeps. Never report an offline Mac as an empty calendar.

Test client-specific features such as proactive meeting preparation and email threading. A direct connector to the original account bypasses local controls. If a native client needs a standard account, compare a separate filtered destination with MCP. Account for extra copies, deletion, revocation, stale data and sync loops before choosing.

## Disclosure history

What should “What did I share?” show? Compare a local receipt containing client, operation, time, policy version and released field names with an encrypted exact answer retained briefly by explicit choice. A receipt cannot reconstruct the answer. Exact history creates a second sensitive store. Decide retention, deletion, backup behavior and what happens when logging fails. Separate a prepared response from confirmed delivery. Revocation stops future access but cannot recall a client's copies or memories.
