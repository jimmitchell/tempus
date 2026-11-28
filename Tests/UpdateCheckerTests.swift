import Foundation
import Testing

@Test
func versionsCompareByNumber() {
    #expect(UpdateChecker.isVersion("1.3.0", newerThan: "1.2.0"))
    #expect(UpdateChecker.isVersion("1.10.0", newerThan: "1.9.0"))
    #expect(UpdateChecker.isVersion("2.0", newerThan: "1.9.9"))
    #expect(!UpdateChecker.isVersion("1.2.0", newerThan: "1.2.0"))
    #expect(!UpdateChecker.isVersion("1.2", newerThan: "1.2.0"))
    #expect(!UpdateChecker.isVersion("1.1.9", newerThan: "1.2.0"))
}

@Test
func unreadableVersionsAreNeverNewer() {
    #expect(!UpdateChecker.isVersion("1.3.0-beta", newerThan: "1.2.0"))
    #expect(!UpdateChecker.isVersion("1.3.0", newerThan: ""))
}

@Test
func readsGitHubReleaseJSON() {
    let json = Data("""
        {"tag_name": "v1.3.0", "html_url": "https://github.com/jimmitchell/tempus/releases/tag/v1.3.0",
         "draft": false, "prerelease": false, "name": "Tempus 1.3.0"}
        """.utf8)
    let release = UpdateChecker.Release(json: json)
    #expect(release?.version == "1.3.0")
    #expect(release?.pageURL == URL(string: "https://github.com/jimmitchell/tempus/releases/tag/v1.3.0"))
}

@Test
func skipsPrereleasesAndBadJSON() {
    let prerelease = Data("""
        {"tag_name": "v2.0.0", "html_url": "https://github.com/jimmitchell/tempus/releases/tag/v2.0.0", "prerelease": true}
        """.utf8)
    #expect(UpdateChecker.Release(json: prerelease) == nil)
    #expect(UpdateChecker.Release(json: Data("{\"message\": \"Not Found\"}".utf8)) == nil)
    #expect(UpdateChecker.Release(json: Data("not json".utf8)) == nil)
}
