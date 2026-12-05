#if E2EAPI
  import Foundation
  import Testing

  extension Scenarios {
    /// An Allow given to an older disclosure no longer counts: a launch that holds an Allow on
    /// version 2 opens the consent page at once, with nothing sensed or sent, and Allow again
    /// records version 3 and keeps the settings the person already had.
    ///
    /// Renaming the consent page bumps `Consent.disclosureVersion` (docs/privacy.md "Consent"), so
    /// the Allow the person gave while the page said Athina is asked for again. The replay's
    /// seeded settings carry the Allow re-versioned to 2 (`disclosureVersion:` in `Run.scenario`),
    /// and the page's title and the journal are read through the app's own controls and queries.
    @Test func `consent-reconsent`() async {
      await Run.scenario("consent-reconsent", consented: true, disclosureVersion: 2) { run in
        let control = run.control
        let consentWindow = "Owlside and Your Privacy"

        guard try await control.waitWindow(consentWindow, timeout: 20) else {
          throw AppProcess.Failure("the consent page did not reopen for a version 2 Allow")
        }
        run.check("a version 2 Allow opens the consent page at launch", true, true)
        try await run.picture(consentWindow, "consent-reconsent-window")

        let counts = try await control.journal("counts").first ?? [:]
        run.check("no model call is made before a new Allow", "0", counts["calls"] ?? "?")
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
          try await control.waitSetting("consent.disclosureVersion", equals: .number(3)).ok
        )
        run.check(
          "Allow closes the consent page",
          true,
          try await control.waitWindow(consentWindow, present: false, timeout: 5)
        )
        run.check(
          "the existing settings are kept under the new Allow",
          true,
          try await control.waitSetting("mentor.provider", equals: .string("anthropic")).ok
        )
      }
    }
  }
#endif
