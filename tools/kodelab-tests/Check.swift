import Foundation
// KodeLab unit checks: Foundation-only logic in TV/Sources/KodeLab/*Logic.swift.
nonisolated(unsafe) var kodelabFailures = 0
func check(_ ok: Bool, _ name: String, line: Int = #line) {
    if ok { print("ok   \(name)") } else { kodelabFailures += 1; print("FAIL \(name) (line \(line))") }
}
