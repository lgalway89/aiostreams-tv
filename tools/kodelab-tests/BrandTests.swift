import Foundation
// KodeLab: branding. Brand colours and the K mark geometry.
func runBrandTests() {
    check(KodeLab.accent == 0xFF3000, "brand: accent is #ff3000")
    check(KodeLab.background == 0x0C0C0C, "brand: background is #0c0c0c")
    check(KodeLab.foreground == 0xEFEFEF, "brand: foreground is #efefef")
    check(KodeLab.accentText == 0xFF5A30, "brand: accent text on dark is #ff5a30")
    let red = hexColorComponents(0xFF3000)
    check(red.0 == 1.0 && red.1 == 48.0 / 255.0 && red.2 == 0.0, "brand: hexColorComponents(0xFF3000) == (1, 48/255, 0)")
    let bg = hexColorComponents(KodeLab.background)
    check(bg.0 == 12.0 / 255.0 && bg.1 == bg.0 && bg.2 == bg.0, "brand: background components are 12/255 grey")
    // favicon.svg: M6 6h4v20H6z M10 16l8-10h5l-8 10 8 10h-5z, square at (18,18) size 8, 32 grid.
    check(KodeLab.markGrid == 32, "brand: mark sits on a 32 unit grid")
    check(KodeLab.markStem.map { [$0.x, $0.y] } == [[6, 6], [10, 6], [10, 26], [6, 26]], "brand: K stem matches favicon")
    check(KodeLab.markArms.map { [$0.x, $0.y] } == [[10, 16], [18, 6], [23, 6], [15, 16], [23, 26], [18, 26]], "brand: K arms match favicon")
    check(KodeLab.markSquare.x == 18 && KodeLab.markSquare.y == 18 && KodeLab.markSquare.size == 8, "brand: accent square at (18,18) size 8")
    // Splash: the accent square pulses at most twice, never under Reduce Motion.
    check(KodeLab.splashPulses(reduceMotion: false) == 2, "brand: splash pulses twice")
    check(KodeLab.splashPulses(reduceMotion: true) == 0, "brand: splash is static under Reduce Motion")
}
