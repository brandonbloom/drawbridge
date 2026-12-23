# Detection rules and secret registry

Start with an internal Swift module. The registry describes sensitive values and formats. Detectors locate candidate regions. A separate policy decides whether a finding is permitted, masked, replaced, withheld or escalated for review. The same detector can protect a published title and flag a fixture export.

## Fixture workbench

Use `drawbridge rules --list --json` to inspect the built-in booking reference and meeting passcode definitions. The Mac workbench and `drawbridge rules --detector meeting.passcode` evaluate the same fictional examples. The executable subset supports literal context labels, an uppercase alphanumeric candidate of 1–32 bytes, a fixed trailing boundary, required letter and digit checks and one excluded prefix. Each text part has a 64 KiB limit and a shared budget of 256 matches across up to 16 detectors. Each detector reads the original input. Overlapping findings share one mask with all contributing detector versions. Invalid or incomplete scans block publication. Draft changes do not modify the active profile. Arbitrary regexes, registry enrollment and GitHub export remain design work.

## A rule in the workbench

Use [GitHub's custom pattern fields](https://docs.github.com/en/code-security/reference/secret-security/custom-patterns) as the authoring model. The before and after expressions constrain the surroundings. Only the secret span is selected. Additional requirements apply to that span. The following notation illustrates the data model without choosing a file format.

```yaml
id: travel.confirmation
name: Booking reference
match:
  before: '(Confirmation|Booking reference)[: ]+'
  secret: '[A-Z0-9]{6}'
  after: '\z|[^0-9A-Za-z]'
  must_match: ['[A-Z]', '[0-9]']
  must_not_match: ['^TEST']
examples:
  positive:
    - input: 'Flight UA123 · Confirmation X7K2PQ'
      expected: 'X7K2PQ'
    - input: 'Booking reference: ABC123'
      expected: 'ABC123'
  negative:
    - 'Flight UA123'
    - 'Confirmation TEST01'
```

This example deliberately covers a narrow mixed-letter-and-digit format. An all-letter reference would escape it. The workbench should make such gaps easy to demonstrate.

Give each expression a labeled field. Preview selected spans and the masked result side by side. Run positive and negative fixtures on every edit, including exact expected spans. Offer a local dry run against explicitly selected records and compare the proposed rule with its saved version. Keep private samples and counts local. Show compatibility and export scope before enabling a destination.

## Local capabilities

- **Extraction** finds plausible candidates by format or context. Specify boundaries, normalization and case handling per detector. Keep a mapping back to the unmodified input.
- **Recognition** can check a candidate against a registered keyed fingerprint, a checksum or a structured validator. Use a scoped HMAC key held separately from registry entries. A fingerprint alone cannot locate arbitrary substrings. Protect short codes against guessing and restrict access to matching operations.
- **Registry entries** carry scope, type, normalization version and optional expiry. Keep enrollment explicit initially. Decide separately whether automatic enrollment across sources is ever appropriate.
- **Composition** can add proximity, keyword filters, entropy and scoped exceptions as concrete cases arise. Bound evaluation time and memory. An invalid rule, budget overrun or incomplete scan cannot count as a clean result.
- **Optional semantic checks** may use Apple Foundation Models on device to flag additional sensitive content. Use constrained labels, no tools and no cloud fallback. A model cannot grant permission. If a required check fails, hold the affected content or use a separately authorized, less revealing view.

Rules are declarative. They cannot run scripts, load code or contact verification services. Only named, trusted local validators can run. Keep sensitive labels out of published output.

## GitHub policy integration

Export only explicitly selected rules to an authorized target. Preview the exact name, pattern, delimiters and additional requirements. Patterns can contain private literals. Never export registry fingerprints, keys, private examples or matching records. Reject unsupported semantics instead of silently dropping local constraints.

GitHub uses a Hyperscan subset of PCRE. Test translated behavior with synthetic fixtures, including boundary and newline cases. Use the [custom patterns API](https://docs.github.com/en/rest/secret-scanning/custom-patterns) where [target eligibility and permissions](https://docs.github.com/en/code-security/how-tos/secure-your-secrets/customize-leak-detection/define-custom-patterns) allow it. Track remote edits and review conflicts before overwriting rules. GitHub receives detector definitions through the control plane. Exact-value recognition stays local.

## Design references

- [Gitleaks](https://github.com/gitleaks/gitleaks) demonstrates capture-group selection, scoped exceptions and proximity constraints.
- [TruffleHog](https://docs.trufflesecurity.com/custom-detectors) separates discovery from verification. Drawbridge keeps verification local.
- [Presidio](https://github.com/data-privacy-stack/presidio/blob/main/presidio-analyzer/presidio_analyzer/pattern_recognizer.py) illustrates contextual recognition and validation of personal information.
- [LM Studio Auto Review](https://lmstudio.ai/blog/how-auto-review-works) motivates a deterministic first pass before optional model review. Drawbridge checks the final disclosure independently of both.

Keep Calendar, remote clients and Mac UI dependencies outside the module. The [roadmap](PLAN.md) includes standalone extraction once Drawbridge has exercised these boundaries.
