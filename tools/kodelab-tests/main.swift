import Foundation
// Each feature adds its own run<Feature>Tests() call below.
// KodeLab tests: calls
runBrandTests()
runStreamBadgesTests()
runAutoSkipTests()
runContinueTests()
runTop10Tests()
runSurpriseTests()
runServiceBrandTests()
runGlassBrowseTests()
runNightlyTests()
print(kodelabFailures == 0 ? "ALL KODELAB CHECKS PASSED" : "\(kodelabFailures) KODELAB CHECK(S) FAILED")
exit(kodelabFailures == 0 ? 0 : 1)
