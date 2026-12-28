import Testing

@testable import DrawbridgeKit

@Suite struct AgentCheckTests {
  @Test(arguments: AgentCheck.Signal.allCases)
  func refusesEachMarker(_ signal: AgentCheck.Signal) {
    #expect(!signal.markers.isEmpty)
    for name in signal.markers {
      for value in ["1", "0", "", "canary"] {
        #expect(AgentCheck.run(environment: ["PATH": "/bin", name: value]) == .refused(signal))
      }
    }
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

  @Test func ignoresMarkersInValues() throws {
    let marker = try #require(AgentCheck.Signal.claudeCode.markers.first)
    #expect(AgentCheck.run(environment: ["NOTE": "\(marker)=1"]) == .clear)
  }

  @Test func namesProductBeforeConvention() throws {
    let generic = try #require(AgentCheck.Signal.generic.markers.first)
    let codex = try #require(AgentCheck.Signal.codex.markers.first)
    #expect(AgentCheck.run(environment: [generic: "x", codex: "1"]) == .refused(.codex))
  }

  @Test func resultOmitsValues() throws {
    let marker = try #require(AgentCheck.Signal.claudeCode.markers.first)
    let result = AgentCheck.run(environment: [marker: "canary-7431"])
    #expect(!String(reflecting: result).contains("canary"))
  }
}
