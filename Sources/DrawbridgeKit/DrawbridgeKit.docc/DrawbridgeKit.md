# ``DrawbridgeKit``

Keep private data out of reach of accidental use in your own app.

## Overview

Add the Drawbridge repository to a Swift package or Xcode project, pinned to an exact
revision, and link the `DrawbridgeKit` product. It supports macOS 27 and iOS, and the
library itself has no dependencies.

### Refuse real data in a coding agent's environment

Run ``AgentCheck`` before opening sensitive storage, resolving credentials, requesting
source permissions or sending data:

```swift
import DrawbridgeKit

switch AgentCheck.run() {
case .clear:
  openLibrary()
case .refused(let signal):
  showRefusal("Real data is unavailable: found \(signal.rawValue) markers.")
}
```

The app decides how to present a refusal. Offer fictional data and no way to continue.
In tests, pass an environment to ``AgentCheck/run(environment:)`` so that results do not
depend on where the tests run.

### Know the limits

The check mainly protects command-line tools. An app or helper opened through macOS does
not inherit a shell's markers, and an iOS app has none. The check prevents accidents and
is not a security boundary.

It looks only at variable names, so a marker set to `0` or an empty string still refuses.
Known false positives:

- `AGENT` and `AI_AGENT` are generic names that an unrelated tool or CI system may set.
- Some editors set agent markers in their integrated terminals, including when a person
  is typing. Use a separate terminal for real data.
- A process started from an agent's shell keeps its markers after the agent exits.

## Topics

### Coding agents

- ``AgentCheck``
