import Foundation
// Task 1: Top 10 rows. Detection by row name, ranking in the server's order.
func runTop10Tests() {
    check(top10Kind(rowName: "Top 10 Movies") == .movies, "top10: 'Top 10 Movies' is movies")
    check(top10Kind(rowName: "FlixPatrol Top 10 Series") == .series, "top10: 'FlixPatrol Top 10 Series' is series")
    check(top10Kind(rowName: "top10 shows") == .series, "top10: 'top10 shows' is series")
    check(top10Kind(rowName: "Top 10 TV") == .series, "top10: 'Top 10 TV' is series")
    check(top10Kind(rowName: "  TOP  10   MOVIES ") == .movies, "top10: odd casing and spacing still match")
    check(top10Kind(rowName: "Popular Movies") == nil, "top10: 'Popular Movies' is not top 10")
    check(top10Kind(rowName: "Top 100 Movies") == nil, "top10: 'Top 100 Movies' is not top 10")
    check(top10Kind(rowName: "Top 10") == nil, "top10: 'Top 10' with no kind is nil")
    check(top10Kind(rowName: "Top 10 Showtime") == nil, "top10: 'Showtime' is not a show token")
    check(top10Kind(rowName: "") == nil, "top10: empty name is nil")

    let ranked = top10Ranked(Array(1...14))
    check(ranked.map(\.rank) == Array(1...10), "top10: more than 10 items ranks only 1...10")
    check(ranked.first?.item == 1 && ranked.last?.item == 10, "top10: keeps the server's order")
    check(top10Ranked([Int]()).isEmpty, "top10: no items gives no ranks")
    check(top10Ranked(["a", "b", "c"]).map(\.rank) == [1, 2, 3], "top10: fewer than 10 ranks what there is")
}
