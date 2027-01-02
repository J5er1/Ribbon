import XCTest
@testable import RibbonCore

// What's new (A61): who sees the screen, and what the phone records after.
final class WhatsNewTests: XCTestCase {
    let newer = WhatsNewRelease(id: "2027-03-later", items: [.followingWords])
    let older = WhatsNewRelease(id: "2026-10-original", items: [.original, .ownVersion, .followingWords])
    /// Whatever release is newest: the rules hold for every one of them.
    let latest = WhatsNew.releases[0]

    // MARK: Today's release

    func testTodaysRelease() {
        XCTAssertEqual(WhatsNew.releases.first?.id, "2027-01-scan")
        XCTAssertEqual(WhatsNew.releases.first?.released, "2027-01-02")
        XCTAssertEqual(WhatsNew.releases.first?.items, [.scanInvite, .signingOut])
        // One page (A82) before that.
        let onePage = WhatsNew.releases.dropFirst().first
        XCTAssertEqual(onePage?.id, "2026-12-one-page")
        XCTAssertEqual(onePage?.released, "2026-12-31")
        XCTAssertEqual(onePage?.items, [.onePage, .theirPage])
        // The new look (A76–A80) before that.
        let newLook = WhatsNew.releases.dropFirst(2).first
        XCTAssertEqual(newLook?.id, "2026-12-new-look")
        XCTAssertEqual(newLook?.released, "2026-12-30")
        XCTAssertEqual(
            newLook?.items,
            [.newLook, .saidBack, .marksLive, .catchUp, .readTonight, .listenTogether, .takeTurns, .givenWord, .laidRibbon, .keepsake, .whoComesIn])
        // Cards the room writes (A75) before that.
        let cards = WhatsNew.releases.dropFirst(3).first
        XCTAssertEqual(cards?.id, "2026-10-cards")
        XCTAssertEqual(cards?.items, [.askTheRoom])
        // The visual pass (A74) before that.
        let light = WhatsNew.releases.dropFirst(4).first
        XCTAssertEqual(light?.id, "2026-10-light")
        XCTAssertEqual(light?.items, [.softLight, .quotedMarks, .numbersStay, .wavesFill])
        // Closing a room (A73) before that.
        let closing = WhatsNew.releases.dropFirst(5).first
        XCTAssertEqual(closing?.id, "2026-10-closing")
        XCTAssertEqual(closing?.items, [.closingARoom])
        // Being found (A72) before that.
        let found = WhatsNew.releases.dropFirst(6).first
        XCTAssertEqual(found?.id, "2026-10-found")
        XCTAssertEqual(found?.items, [.findARoom, .beingFound])
        // A room of twelve (A70) before that.
        let twelve = WhatsNew.releases.dropFirst(7).first
        XCTAssertEqual(twelve?.id, "2026-10-twelve")
        XCTAssertEqual(twelve?.items, [.roomOfTwelve, .fourInks])
        // The front of the book (A67–A69) before that.
        let flyleaf = WhatsNew.releases.dropFirst(8).first
        XCTAssertEqual(flyleaf?.id, "2026-10-flyleaf")
        XCTAssertEqual(
            flyleaf?.items,
            [.flyleaf, .yourShelf, .versionsByReading, .yourPage, .typeface, .notificationsByName, .quietHoursNight])
        // The Hebrew made easy to read (A66) belongs to the release before that.
        let following = WhatsNew.releases.dropFirst(9).first
        XCTAssertEqual(following?.id, "2026-10-following")
        XCTAssertEqual(
            following?.items,
            [.followingStays, .nativeSelection, .roomGroups, .lordReadsLord, .originalReadable])
    }

    // Read again from You (A65): every release, newest first, each dated,
    // and every thing new told in exactly one of them.
    func testTheListReadsNewestFirstAndTellsEachThingOnce() {
        let ids = WhatsNew.releases.map(\.id)
        XCTAssertEqual(ids, ["2027-01-scan", "2026-12-one-page", "2026-12-new-look", "2026-10-cards", "2026-10-light", "2026-10-closing", "2026-10-found", "2026-10-twelve", "2026-10-flyleaf", "2026-10-following", "2026-10-original"])
        XCTAssertEqual(Set(ids).count, ids.count)
        let days = WhatsNew.releases.map(\.released)
        XCTAssertTrue(days.allSatisfy { $0.count == 10 })
        XCTAssertEqual(days, days.sorted(by: >))
        let told = WhatsNew.releases.flatMap(\.items)
        XCTAssertEqual(Set(told), Set(WhatsNewItem.allCases))
        XCTAssertEqual(told.count, WhatsNewItem.allCases.count)
    }

    // Someone who saw an earlier release's screen sees this one's, once —
    // and someone two behind hears about this one, not the backlog.
    func testAnUpdaterWhoSawAnEarlierOneSeesThisOne() {
        XCTAssertEqual(
            WhatsNew.toShow(lastSeen: "2026-10-closing", hasHistory: true, plainLaunch: true)?.id,
            "2027-01-scan")
        XCTAssertEqual(
            WhatsNew.toShow(lastSeen: "2026-10-found", hasHistory: true, plainLaunch: true)?.id,
            "2027-01-scan")
        XCTAssertEqual(
            WhatsNew.toShow(lastSeen: "2026-10-original", hasHistory: true, plainLaunch: true)?.id,
            "2027-01-scan")
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: "2026-10-closing", hasHistory: true, plainLaunch: true, shown: true),
            "2027-01-scan")
        XCTAssertNil(WhatsNew.toShow(lastSeen: "2027-01-scan", hasHistory: true, plainLaunch: true))
    }

    func testItemRawValues() throws {
        XCTAssertEqual(WhatsNewItem.original.rawValue, "original")
        XCTAssertEqual(WhatsNewItem.ownVersion.rawValue, "ownVersion")
        XCTAssertEqual(WhatsNewItem.followingWords.rawValue, "followingWords")
        XCTAssertEqual(WhatsNewItem.followingStays.rawValue, "followingStays")
        XCTAssertEqual(WhatsNewItem.nativeSelection.rawValue, "nativeSelection")
        XCTAssertEqual(WhatsNewItem.roomGroups.rawValue, "roomGroups")
        XCTAssertEqual(WhatsNewItem.lordReadsLord.rawValue, "lordReadsLord")
        XCTAssertEqual(WhatsNewItem.originalReadable.rawValue, "originalReadable")
        XCTAssertEqual(WhatsNewItem.flyleaf.rawValue, "flyleaf")
        XCTAssertEqual(WhatsNewItem.yourShelf.rawValue, "yourShelf")
        XCTAssertEqual(WhatsNewItem.versionsByReading.rawValue, "versionsByReading")
        XCTAssertEqual(WhatsNewItem.yourPage.rawValue, "yourPage")
        XCTAssertEqual(WhatsNewItem.notificationsByName.rawValue, "notificationsByName")
        XCTAssertEqual(WhatsNewItem.quietHoursNight.rawValue, "quietHoursNight")
        XCTAssertEqual(WhatsNewItem.typeface.rawValue, "typeface")
        XCTAssertEqual(WhatsNewItem.roomOfTwelve.rawValue, "roomOfTwelve")
        XCTAssertEqual(WhatsNewItem.fourInks.rawValue, "fourInks")
        XCTAssertEqual(WhatsNewItem.findARoom.rawValue, "findARoom")
        XCTAssertEqual(WhatsNewItem.beingFound.rawValue, "beingFound")
        XCTAssertEqual(WhatsNewItem.closingARoom.rawValue, "closingARoom")
        XCTAssertEqual(WhatsNewItem.softLight.rawValue, "softLight")
        XCTAssertEqual(WhatsNewItem.quotedMarks.rawValue, "quotedMarks")
        XCTAssertEqual(WhatsNewItem.numbersStay.rawValue, "numbersStay")
        XCTAssertEqual(WhatsNewItem.wavesFill.rawValue, "wavesFill")
        XCTAssertEqual(WhatsNewItem.askTheRoom.rawValue, "askTheRoom")
        XCTAssertEqual(WhatsNewItem.newLook.rawValue, "newLook")
        XCTAssertEqual(WhatsNewItem.saidBack.rawValue, "saidBack")
        XCTAssertEqual(WhatsNewItem.marksLive.rawValue, "marksLive")
        XCTAssertEqual(WhatsNewItem.catchUp.rawValue, "catchUp")
        XCTAssertEqual(WhatsNewItem.readTonight.rawValue, "readTonight")
        XCTAssertEqual(WhatsNewItem.listenTogether.rawValue, "listenTogether")
        XCTAssertEqual(WhatsNewItem.takeTurns.rawValue, "takeTurns")
        XCTAssertEqual(WhatsNewItem.givenWord.rawValue, "givenWord")
        XCTAssertEqual(WhatsNewItem.laidRibbon.rawValue, "laidRibbon")
        XCTAssertEqual(WhatsNewItem.keepsake.rawValue, "keepsake")
        XCTAssertEqual(WhatsNewItem.whoComesIn.rawValue, "whoComesIn")
        XCTAssertEqual(WhatsNewItem.onePage.rawValue, "onePage")
        XCTAssertEqual(WhatsNewItem.theirPage.rawValue, "theirPage")
        XCTAssertEqual(WhatsNewItem.scanInvite.rawValue, "scanInvite")
        XCTAssertEqual(WhatsNewItem.signingOut.rawValue, "signingOut")
        let json = try JSONEncoder().encode([WhatsNewItem.original, .ownVersion, .followingWords])
        XCTAssertEqual(String(decoding: json, as: UTF8.self), #"["original","ownVersion","followingWords"]"#)
    }

    // MARK: The rules

    func testNoReleasesShowsNothing() {
        XCTAssertNil(WhatsNew.toShow(lastSeen: nil, hasHistory: true, plainLaunch: true, releases: []))
        XCTAssertNil(WhatsNew.seenAfter(lastSeen: nil, hasHistory: true, plainLaunch: true, shown: true, releases: []))
        XCTAssertNil(WhatsNew.toShow(lastSeen: nil, hasHistory: false, plainLaunch: true, releases: []))
        XCTAssertNil(WhatsNew.seenAfter(lastSeen: nil, hasHistory: false, plainLaunch: true, shown: false, releases: []))
    }

    func testFreshInstallRecordsAndSkips() {
        XCTAssertNil(WhatsNew.toShow(lastSeen: nil, hasHistory: false, plainLaunch: true))
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: nil, hasHistory: false, plainLaunch: true, shown: false),
            latest.id)
        // A fresh install opened from an invite is still a fresh install.
        XCTAssertNil(WhatsNew.toShow(lastSeen: nil, hasHistory: false, plainLaunch: false))
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: nil, hasHistory: false, plainLaunch: false, shown: false),
            latest.id)
        // And the launch after onboarding has nothing to tell.
        XCTAssertNil(WhatsNew.toShow(lastSeen: latest.id, hasHistory: true, plainLaunch: true))
    }

    func testUpdateFromPreFeatureBuildShows() {
        XCTAssertEqual(WhatsNew.toShow(lastSeen: nil, hasHistory: true, plainLaunch: true), latest)
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: nil, hasHistory: true, plainLaunch: true, shown: true),
            latest.id)
    }

    func testSameReleaseTwiceShowsOnce() {
        let first = WhatsNew.toShow(lastSeen: nil, hasHistory: true, plainLaunch: true)
        XCTAssertEqual(first, latest)
        let recorded = WhatsNew.seenAfter(lastSeen: nil, hasHistory: true, plainLaunch: true, shown: first != nil)
        XCTAssertEqual(recorded, latest.id)
        XCTAssertNil(WhatsNew.toShow(lastSeen: recorded, hasHistory: true, plainLaunch: true))
        XCTAssertNil(WhatsNew.seenAfter(lastSeen: recorded, hasHistory: true, plainLaunch: true, shown: false))
    }

    func testLinkLaunchSkipsAndRecordsNothingThenNextPlainLaunchShows() {
        XCTAssertNil(WhatsNew.toShow(lastSeen: nil, hasHistory: true, plainLaunch: false))
        XCTAssertNil(WhatsNew.seenAfter(lastSeen: nil, hasHistory: true, plainLaunch: false, shown: false))
        XCTAssertEqual(WhatsNew.toShow(lastSeen: nil, hasHistory: true, plainLaunch: true), latest)
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: nil, hasHistory: true, plainLaunch: true, shown: true),
            latest.id)
    }

    func testOlderLastSeenShowsLatestOnly() {
        let releases = [newer, older]
        let shown = WhatsNew.toShow(lastSeen: "2026-10-original", hasHistory: true, plainLaunch: true, releases: releases)
        XCTAssertEqual(shown, newer)
        XCTAssertEqual(shown?.items, [.followingWords])
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: "2026-10-original", hasHistory: true, plainLaunch: true, shown: true, releases: releases),
            "2027-03-later")
        // Someone two releases behind hears about the latest, not the backlog.
        XCTAssertEqual(WhatsNew.toShow(lastSeen: nil, hasHistory: true, plainLaunch: true, releases: releases), newer)
    }

    func testUnknownLastSeenShowsLatest() {
        XCTAssertEqual(WhatsNew.toShow(lastSeen: "2025-01-withdrawn", hasHistory: true, plainLaunch: true), latest)
        XCTAssertEqual(
            WhatsNew.seenAfter(lastSeen: "2025-01-withdrawn", hasHistory: true, plainLaunch: true, shown: true),
            latest.id)
    }

    func testNotShownRecordsNothing() {
        XCTAssertNil(WhatsNew.seenAfter(lastSeen: nil, hasHistory: true, plainLaunch: true, shown: false))
        XCTAssertNil(WhatsNew.seenAfter(lastSeen: "2025-01-withdrawn", hasHistory: true, plainLaunch: true, shown: false))
    }
}
