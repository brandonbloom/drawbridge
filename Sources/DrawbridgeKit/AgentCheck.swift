import Foundation

/// Detects a likely coding-agent environment so an app can refuse real-data work.
///
/// Call ``run(environment:)`` before opening sensitive storage, resolving credentials,
/// requesting source permissions or sending data. The check prevents accidents. It is not a
/// security boundary: a clear result proves nothing about the caller, and an app opened through
/// the system does not inherit the markers in a shell.
public enum AgentCheck {
  /// The outcome of a check.
  public enum Result: Equatable, Sendable {
    /// No known marker is present. This does not show that a person is present.
    case clear
    /// A marker is present. Do not continue with real data, and offer no way around the refusal.
    case refused(Signal)
  }

  /// The kind of marker found. It never carries a value from the environment.
  public enum Signal: String, CaseIterable, Sendable {
    case claudeCode = "claude-code"
    case codex
    case cursor
    case geminiCLI = "gemini-cli"
    case gitHubCopilot = "github-copilot"
    case openCode = "opencode"
    /// A cross-agent convention that does not identify a known product.
    case generic

    /// Environment variable names that identify this kind of signal.
    var markers: [String] {
      switch self {
      case .claudeCode:
        ["CLAUDECODE", "CLAUDE_CODE", "CLAUDE_CODE_SESSION_ID", "CLAUDE_CODE_CHILD_SESSION"]
      case .codex: ["CODEX_SHELL", "CODEX_THREAD_ID", "CODEX_SANDBOX", "CODEX_CI"]
      // CURSOR_TRACE_ID is left out because a person's terminal in the editor also has it.
      case .cursor: ["CURSOR_AGENT"]
      case .geminiCLI: ["GEMINI_CLI"]
      // COPILOT_MODEL and similar settings are left out because people export them.
      case .gitHubCopilot: ["COPILOT_CLI", "COPILOT_AGENT_SESSION_ID"]
      case .openCode: ["OPENCODE", "OPENCODE_CLIENT"]
      case .generic: ["AI_AGENT", "AGENT"]
      }
    }
  }

  /// Checks an environment for known agent markers.
  ///
  /// Only variable names are examined. A marker counts even when its value is empty or `0`.
  /// When several kinds are present, the result names a product before a generic convention.
  ///
  /// - Parameter environment: The variables to examine. Pass a dictionary only in tests.
  public static func run(
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> Result {
    for signal in Signal.allCases
    where signal.markers.contains(where: { environment.keys.contains($0) }) {
      return .refused(signal)
    }
    return .clear
  }
}
