# Security and privacy

Drawbridge is in design. No implementation has been audited.

Use [private vulnerability reporting](https://github.com/brandonbloom/drawbridge/security/advisories/new) for security issues. Give reproduction steps using fictional data. Never send live credentials or personal records.

Use invented fixtures in code, tests, documentation, screenshots and issues. Keep local configuration, account identifiers, database exports, event payloads and deployment details outside this repository. Review the entire staged diff and commit metadata before publishing. Run a local secret scan such as `gitleaks git --staged --redact`. GitHub secret scanning and push protection cover supported patterns and can miss private content.

If a credential leaks, revoke or rotate it immediately. Stop further publication, notify the maintainer privately and coordinate removal from history and artifacts. Deleting the latest copy cannot revoke access or erase existing clones.
