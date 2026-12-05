#if E2EAPI
  import Foundation
  import Testing

  extension Scenarios {
    /// An Allow given to an older disclosure no longer counts: a launch that holds an Allow on
    /// version 2 opens the consent page at once, with nothing sensed or sent, and Allow again
    /// records the current disclosure and keeps the settings the person already had.
    ///
    /// Renaming the consent page bumps `Consent.disclosureVersion` (docs/privacy.md "Consent"), so
    /// the Allow the person gave while the page said Athina is asked for again. The replay's
    /// seeded settings carry the Allow re-versioned to 2 (`disclosureVersion:` in `Run.scenario`),
    /// and the page's title and the journal are read through the app's own controls and queries.
    @Test func `consent-reconsent`() async {
      await Run.scenario("consent-reconsent", consented: true, disclosureVersion: 2) { run in
        let control = run.control
        let consentWindow = "Owlside and Your Privacy"
        // The disclosure the seed answers, which is the one Allow records.
        let current = try Self.seededDisclosureVersion()

        guard try await control.waitWindow(consentWindow, timeout: 20) else {
          throw AppProcess.Failure("the consent page did not reopen for a version 2 Allow")
        }
        run.check("a version 2 Allow opens the consent page at launch", true, true)
        try await run.picture(consentWindow, "consent-reconsent-window")

        // Nothing sensed, journaled or called while the page waits, as consent-first checks.
        let observed = try await run.observeDocument("reading-notes.txt")
        run.check("a window in front before Allow is not kept", false, observed?.kept)
        run.check(
          "the replay clock moves a minute on before Allow",
          true,
          try await control.advance(seconds: 60).ok
        )
        let counts = try await control.journal("counts").first ?? [:]
        let switches = try await control.journal("events").filter {
          ["appSwitch", "windowSwitch", "excluded", "idleStart", "idleEnd"].contains(
            $0["kind"] ?? ""
          )
        }
        run.check(
          "nothing is sensed, journaled or sent before a new Allow",
          "0 observations, 0 switches, 0 calls",
          "\(counts["observations"] ?? "?") observations, \(switches.count) switches, "
            + "\(counts["calls"] ?? "?") calls"
        )
        run.check(
          "the menu says Owlside is not watching until Allow",
          true,
          try await control.menu().map(\.title)
            .contains("Not watching until you allow it")
        )

        run.check(
          "the click on Allow lands",
          true,
          try await control.click(.identifier("consent.allow", in: consentWindow)).ok
        )
        run.check(
          "Allow is recorded at the current disclosure",
          true,
          try await control.waitSetting(
            "consent.disclosureVersion",
            equals: .number(Double(current))
          ).ok
        )
        run.check(
          "Allow closes the consent page",
          true,
          try await control.waitWindow(consentWindow, present: false, timeout: 5)
        )
        // A value the seed sets away from its default (20 seconds), so a reset would fail it.
        run.check(
          "the existing settings are kept under the new Allow",
          true,
          try await control.waitSetting(
            "mentor.triageMinInterval",
            equals: .number(5)
          ).ok
        )
      }
    }

    /// The disclosure version the seeded settings answer, which Allow must record.
    private static func seededDisclosureVersion() throws -> Int {
      let data = try Data(contentsOf: Configuration.current.settings)
      guard
        let fields = try JSONSerialization.jsonObject(with: data) as? [String: Any],
        let consent = fields["consent"] as? [String: Any],
        let version = consent["disclosureVersion"] as? Int
      else { throw AppProcess.Failure("the seeded settings hold no disclosure version") }
      return version
    }
  }
#endif
