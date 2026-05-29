//
//  LocalizationTests.swift
//  NativeJavaApplicationStubTests
//

import Testing

@testable import NativeJavaApplicationStub

struct LocalizationTests {
    @Test func localizations_haveRequiredNonEmptyStrings() {
        let localizations: [Localization] = [
            .english,
            .german,
            .french,
            .chineseSimplified,
            .spanish,
            .brazilianPortuguese,
        ]

        for localization in localizations {
            #expect(localization.okButtonText.isEmpty == false)
            #expect(localization.errorLaunchingAppName.isEmpty == false)
            #expect(localization.noSuitableJava.isEmpty == false)
            #expect(localization.javaDownload.isEmpty == false)
        }
    }

    @Test func localizations_keepJavaVersionPlaceholder() {
        let localizations: [Localization] = [
            .english,
            .german,
            .french,
            .chineseSimplified,
            .spanish,
            .brazilianPortuguese,
        ]

        for localization in localizations {
            #expect(localization.noSuitableJava.contains("%@"))
        }
    }

    @Test func preferred_hasValidShape() {
        let preferred = Localization.preferred

        #expect(preferred.okButtonText.isEmpty == false)
        #expect(preferred.errorLaunchingAppName.isEmpty == false)
        #expect(preferred.noSuitableJava.contains("%@"))
        #expect(preferred.javaDownload.isEmpty == false)
    }
}
