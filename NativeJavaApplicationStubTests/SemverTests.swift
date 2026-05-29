//
//  SemverTests.swift
//  NativeJavaApplicationStubTests
//

import Testing

@testable import NativeJavaApplicationStub

struct SemverTests {
    @Test func parse_semverCoreBehavior() throws {
        let v9 = try Semver("9")
        #expect(
            v9.major == .finite(9) && v9.minor == .finite(0) && v9.patch == .finite(0)
                && v9.build == .finite(0))

        let v10_0_1_123 = try Semver("10.0.1_123")
        #expect(
            v10_0_1_123.major == .finite(10) && v10_0_1_123.minor == .finite(0)
                && v10_0_1_123.patch == .finite(1) && v10_0_1_123.build == .finite(123))

        #expect(throws: Semver.Error.self) {
            try Semver("9.a")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("-1.2")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("1.-2")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("1.2.-3")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("1.2.3_-4")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("9..1")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("9.")
        }

        #expect(throws: Semver.Error.self) {
            try Semver("1.*.2")
        }

        #expect(Semver(9) < Semver(10))
        #expect(Semver(9) == v9)
        #expect(Semver(9) != Semver(8))

        #expect(Semver(9) < Semver(10, 0, 1))
        #expect(Semver(9, 2) < Semver(9, 3, 0, 123))
        #expect(Semver(9, 2, 1) != v10_0_1_123)

        #expect(Semver(9, 2, ceiling: true) == Semver(9, 2, ceiling: true))

        #expect(Semver(100000) < .infinite)

        #expect(try Semver(v10_0_1_123.description) == v10_0_1_123)
        #expect(Semver(9).description == "9.0.0_0")
    }

    @Test func parseRange_supportedFormsAndErrors() throws {
        let v160 = Semver(1, 6, 0, 0)
        let v16max = Semver(1, 6, ceiling: true)

        #expect(try Semver.parseRange("1.6") == (lower: v160, upper: v16max))
        #expect(try Semver.parseRange("1.6*") == (lower: v160, upper: v16max))
        #expect(try Semver.parseRange("1.6.*") == (lower: v160, upper: v16max))
        #expect(try Semver.parseRange("1.6+") == (lower: v160, upper: nil))
        #expect(try Semver.parseRange("1.6.+") == (lower: v160, upper: nil))
        #expect(
            try Semver.parseRange("1.6.0") == (lower: v160, upper: Semver(1, 6, 0, ceiling: true)))
        #expect(
            try Semver.parseRange("1.6.0_45") == (
                lower: Semver(1, 6, 0, 45), upper: Semver(1, 6, 0, 45)
            ))
        #expect(try Semver.parseRange("1.6.0_45+") == (lower: Semver(1, 6, 0, 45), upper: nil))

        #expect(
            try Semver.parseRange("9")
                == (
                    lower: Semver(9, 0, 0, 0),
                    upper: Semver(9, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("9*")
                == (
                    lower: Semver(9, 0, 0, 0),
                    upper: Semver(9, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("9.*")
                == (
                    lower: Semver(9, 0, 0, 0),
                    upper: Semver(9, ceiling: true)
                ))
        #expect(try Semver.parseRange("9+") == (lower: Semver(9, 0, 0, 0), upper: nil))
        #expect(
            try Semver.parseRange("9.1")
                == (
                    lower: Semver(9, 1, 0, 0),
                    upper: Semver(9, 1, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("9.1*")
                == (
                    lower: Semver(9, 1, 0, 0),
                    upper: Semver(9, 1, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("9.1.*")
                == (
                    lower: Semver(9, 1, 0, 0),
                    upper: Semver(9, 1, ceiling: true)
                ))
        #expect(try Semver.parseRange("9.1+") == (lower: Semver(9, 1, 0, 0), upper: nil))
        #expect(
            try Semver.parseRange("9.1.3")
                == (
                    lower: Semver(9, 1, 3, 0),
                    upper: Semver(9, 1, 3, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("9.1.3*")
                == (
                    lower: Semver(9, 1, 3, 0),
                    upper: Semver(9, 1, 3, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("9.1.3.*")
                == (
                    lower: Semver(9, 1, 3, 0),
                    upper: Semver(9, 1, 3, ceiling: true)
                ))
        #expect(try Semver.parseRange("9.1.3+") == (lower: Semver(9, 1, 3, 0), upper: nil))

        #expect(
            try Semver.parseRange("8;9")
                == (
                    lower: Semver(8, 0, 0, 0),
                    upper: Semver(9, ceiling: true)
                ))
        #expect(
            try Semver.parseRange("1.2.3.4;5.6.7.8") == (
                lower: Semver(1, 2, 3, 4), upper: Semver(5, 6, 7, 8)
            ))
        #expect(
            try Semver.parseRange(" 8 ; 9 ")
                == (
                    lower: Semver(8, 0, 0, 0),
                    upper: Semver(9, ceiling: true)
                ))
        #expect(try Semver.parseRange(" 9.1 + ") == (lower: Semver(9, 1, 0, 0), upper: nil))

        #expect(throws: Semver.Error.self) { try Semver.parseRange("8+;9") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange("10-ea") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange("11;8") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange("8;") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange(";9") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange("-1") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange("1.-2") }
        #expect(throws: Semver.Error.self) { try Semver.parseRange("1; -2") }
    }

    @Test func formatRange_compactAndIntervalForms() {
        #expect(Semver.formatRange(from: nil, to: nil) == "*")

        #expect(
            Semver.formatRange(from: nil, to: Semver(1, 2, 3, 4))
                == "⩽ 1.2.3_4"
        )

        #expect(
            Semver.formatRange(from: Semver(9, 1, 3, 0), to: nil)
                == "⩾ 9.1.3"
        )

        #expect(
            Semver.formatRange(from: Semver(11, 2, 0, 0), to: Semver(11, 2, 0, 0))
                == "11.2.0_0"
        )

        #expect(
            Semver.formatRange(from: nil, to: Semver(11, 2, ceiling: true))
                == "⩽ 11.2"
        )

        #expect(
            Semver.formatRange(from: Semver(1, 2, 3, 4), to: Semver(1, 2, 3, 4))
                == "1.2.3_4"
        )

        #expect(
            Semver.formatRange(from: Semver(11), to: Semver(11, ceiling: true))
                == "11"
        )

        #expect(
            Semver.formatRange(from: Semver(11, 2), to: Semver(11, 2, ceiling: true))
                == "11.2"
        )

        #expect(
            Semver.formatRange(from: Semver(11, 2, 3), to: Semver(11, 2, 3, ceiling: true))
                == "11.2.3"
        )

        #expect(
            Semver.formatRange(from: Semver(11, 2, 3, 4), to: Semver(11, 2, 9, ceiling: true))
                == "11.2.3_4 – 11.2.9"
        )

        #expect(
            Semver.formatRange(from: Semver(11, 2, 3, 4), to: Semver(11, 2, 9, 9))
                == "11.2.3_4 – 11.2.9_9"
        )
    }

    @Test func parse_aliasWildcardsWhenTrailing() throws {
        let vx = try Semver("9.x", ceiling: true)
        #expect(vx == Semver(9, ceiling: true))

        let vinfinity = try Semver("9.∞", ceiling: true)
        #expect(vinfinity == Semver(9, ceiling: true))
    }

    @Test func isValidJava_acceptsLegacyAndModernVersionsOnly() {
        #expect(!Semver.zero.isValidJava)

        #expect(Semver(1, 0, 0, 0).isValidJava)
        #expect(Semver(1, 8, 0, 0).isValidJava)
        #expect(Semver(1, 8, 0, 999).isValidJava)

        #expect(!Semver(1, 9, 0, 0).isValidJava)
        #expect(!Semver(8, 0, 0, 0).isValidJava)

        #expect(Semver(9, 0, 0, 0).isValidJava)
        #expect(Semver(11, 0, 2, 7).isValidJava)
        #expect(Semver(9, ceiling: true).isValidJava)
    }
}
