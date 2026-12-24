import Foundation

/// How counts and "+N more" read, one rule for every page (UI review 28, 29, 10).
public enum CountRules {
    /// A list's search shows only once there's enough to search: past 8 things (build 14, 5.51, 5.71).
    public static func showsFind(_ count: Int) -> Bool { count > 8 }

    /// A section's count, or nil when it says the same as the count at the top of the page
    /// ("21 projects" over "Projects 21"): a count shows once per page.
    public static func section(_ count: Int, page: Int?) -> Int? {
        count == page ? nil : count
    }

    /// How many rows a list that folds after `limit` shows: all of them when only one is left
    /// over, so a card never ends in "+1 more" in place of the one row it hides.
    public static func shown(_ total: Int, limit: Int) -> Int {
        total <= limit + 1 ? total : limit
    }
}
