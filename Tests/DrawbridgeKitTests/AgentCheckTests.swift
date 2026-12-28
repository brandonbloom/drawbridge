import Testing

@testable import DrawbridgeKit

@Suite struct AgentCheckTests {
  /// Spelled out here so that dropping a marker from the library fails a test.
  static let markers: [(String, AgentCheck.Signal)] = [
    ("CLAUDECODE", .claudeCode),
    ("CLAUDE_CODE", .claudeCode),
    ("CLAUDE_CODE_SESSION_ID", .claudeCode),
    ("CLAUDE_CODE_CHILD_SESSION", .claudeCode),
    ("CODEX_SHELL", .codex),
    ("CODEX_THREAD_ID", .codex),
    ("CODEX_SANDBOX", .codex),
    ("CODEX_CI", .codex),
    ("CURSOR_AGENT", .cursor),
    ("GEMINI_CLI", .geminiCLI),
    ("COPILOT_CLI", .gitHubCopilot),
    ("COPILOT_AGENT_SESSION_ID", .gitHubCopilot),
    ("OPENCODE", .openCode),
    ("OPENCODE_CLIENT", .openCode),
    ("AI_AGENT", .generic),
    ("AGENT", .generic),
  ]

  @Test(arguments: markers)
  func refusesEachMarker(_ name: String, _ signal: AgentCheck.Signal) {
    for value in ["1", "0", "", "canary"] {
      #expect(AgentCheck.run(environment: ["PATH": "/bin", name: value]) == .refused(signal))
    }
  }

  @Test func listsEveryMarker() {
    let listed = AgentCheck.Signal.allCases.flatMap(\.markers)
    #expect(listed.sorted() == Self.markers.map(\.0).sorted())
  }

  /// An app opened through the system has none of a shell's markers.
  @Test func missingMarkersAreClear() {
    #expect(AgentCheck.run(environment: [:]) == .clear)
    #expect(AgentCheck.run(environment: ["HOME": "/Users/sample", "PATH": "/bin"]) == .clear)
  }

  @Test(arguments: [
    "SSH_AGENT_PID", "SSH_AUTH_SOCK", "USER_AGENT", "agent", "CURSOR_TRACE_ID", "COPILOT_MODEL",
    "CODEX_HOME", "CLAUDE_CONFIG_DIR",
  ])
  func ignoresUnrelatedNames(_ name: String) {
    #expect(AgentCheck.run(environment: [name: "1"]) == .clear)
  }

  @Test func ignoresMarkersInValues() {
    #expect(AgentCheck.run(environment: ["NOTE": "CLAUDECODE=1"]) == .clear)
  }

  @Test func namesProductBeforeConvention() {
    #expect(AgentCheck.run(environment: ["AI_AGENT": "x", "CODEX_CI": "1"]) == .refused(.codex))
  }

  @Test func resultOmitsValues() {
    let result = AgentCheck.run(environment: ["CLAUDE_CODE_SESSION_ID": "canary-7431"])
    #expect(!String(reflecting: result).contains("canary"))
  }
}
