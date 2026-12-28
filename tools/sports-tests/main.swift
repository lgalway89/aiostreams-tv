import Foundation

// Checks SportsSpoilers against the vectors it shares with sports-hub and the web app:
// swiftc TV/Sources/SportsSpoilers.swift tools/sports-tests/main.swift -o sports-tests && ./sports-tests tools/sports-tests/score_vectors.json
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let vectors = try JSONDecoder().decode([[String]].self, from: data)
var failed = 0
for vector in vectors where SportsSpoilers.hide(vector[0]) != vector[1] {
    failed += 1
    print("\(vector[0]): wanted \(vector[1]), got \(SportsSpoilers.hide(vector[0]))")
}
print("\(vectors.count - failed) of \(vectors.count) passed")
exit(failed == 0 ? 0 : 1)
