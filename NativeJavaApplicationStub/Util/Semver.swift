//
//  Semver.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 27.05.26.
//

import Foundation

/// Represents a semantic-style Java version with four components.
///
/// Components can be finite values (for exact bounds) or unbounded values
/// (for ceiling/range semantics).
public struct Semver {
    /// A single version component.
    public enum Component: Hashable, Comparable, CustomStringConvertible {
        /// A concrete numeric component.
        case finite(UInt)
        /// An unbounded component used for open upper ranges.
        case unbounded

        /// Returns the underlying integer when the component is finite.
        public var finiteValue: UInt? {
            guard case .finite(let value) = self else { return nil }
            return value
        }

        /// Orders finite values before unbounded values.
        public static func < (lhs: Component, rhs: Component) -> Bool {
            switch (lhs, rhs) {
            case (.finite(let lhsValue), .finite(let rhsValue)):
                return lhsValue < rhsValue
            case (.finite, .unbounded):
                return true
            case (.unbounded, .finite), (.unbounded, .unbounded):
                return false
            }
        }

        /// Human-readable representation used in rendered version strings.
        public var description: String {
            switch self {
            case .finite(let value):
                return String(value)
            case .unbounded:
                return "∞"
            }
        }
    }

    /// Major version component.
    public let major: Component
    /// Minor version component.
    public let minor: Component
    /// Patch version component.
    public let patch: Component
    /// Build version component.
    public let build: Component

    // MARK: - Constructors

    /// Creates a version.
    ///
    /// Missing components are filled with either `0` or unbounded values,
    /// depending on the `ceiling` flag.
    ///
    /// - Parameters:
    ///   - ceiling: When `true`, missing components become unbounded.
    public init(ceiling: Bool = false) {
        try! self.init(components: nil, ceiling: ceiling)
    }

    /// Creates a version from integer components.
    ///
    /// Missing components are filled with either `0` or unbounded values,
    /// depending on the `ceiling` flag.
    ///
    /// - Parameters:
    ///   - major: Major version component.
    ///   - ceiling: When `true`, missing components become unbounded.
    public init(_ major: UInt, ceiling: Bool = false) {
        try! self.init(components: .finite(major), ceiling: ceiling)
    }

    /// Creates a version from integer components.
    ///
    /// Missing components are filled with either `0` or unbounded values,
    /// depending on the `ceiling` flag.
    ///
    /// - Parameters:
    ///   - major: Major version component.
    ///   - minor: Minor version component.
    ///   - ceiling: When `true`, missing components become unbounded.
    public init(_ major: UInt, _ minor: UInt, ceiling: Bool = false) {
        try! self.init(components: .finite(major), .finite(minor), ceiling: ceiling)
    }

    /// Creates a version from integer components.
    ///
    /// Build is either `0` or unbounded value, depending on the `ceiling` flag.
    ///
    /// - Parameters:
    ///   - major: Major version component.
    ///   - minor: Minor version component.
    ///   - patch: Patch version component.
    ///   - ceiling: When `true`, missing components become unbounded.
    public init(_ major: UInt, _ minor: UInt, _ patch: UInt, ceiling: Bool = false) {
        try! self.init(components: .finite(major), .finite(minor), .finite(patch), ceiling: ceiling)
    }

    /// Creates a version from integer components.
    ///
    /// - Parameters:
    ///   - major: Major version component.
    ///   - minor: Minor version component.
    ///   - patch: Patch version component.
    ///   - build: Build version component.
    public init(_ major: UInt, _ minor: UInt, _ patch: UInt, _ build: UInt) {
        try! self.init(components: .finite(major), .finite(minor), .finite(patch), .finite(build))
    }

    /// Creates a version from optional `Component` values.
    ///
    /// Missing components are filled with either `.finite(0)` or `.unbounded`,
    /// depending on the `ceiling` flag.
    ///
    /// - Parameters:
    ///   - major: Major version component.
    ///   - minor: Minor version component.
    ///   - patch: Patch version component.
    ///   - build: Build version component.
    ///   - ceiling: When `true`, missing components become unbounded.
    /// - Throws: `Semver.Error.invalidNumber` when unbounded components are not trailing.
    public init(
        components major: Component? = nil, _ minor: Component? = nil, _ patch: Component? = nil,
        _ build: Component? = nil,
        ceiling: Bool = false
    ) throws {
        let filler: Component = ceiling ? .unbounded : .finite(0)
        let resolvedMajor = major ?? filler
        let resolvedMinor = minor ?? filler
        let resolvedPatch = patch ?? filler
        let resolvedBuild = build ?? filler
        let resolvedComponents = [resolvedMajor, resolvedMinor, resolvedPatch, resolvedBuild]

        // has to be unbounded components can only appear as a trailing suffix (e.g. 11.* or 11.2.*).
        if let firstUnboundedIndex = resolvedComponents.firstIndex(of: .unbounded),
            resolvedComponents.dropFirst(firstUnboundedIndex + 1).contains(where: {
                $0 != .unbounded
            })
        {
            throw Error.invalidNumber(
                "\(resolvedMajor).\(resolvedMinor).\(resolvedPatch)_\(resolvedBuild)"
            )
        }

        self.major = resolvedMajor
        self.minor = resolvedMinor
        self.patch = resolvedPatch
        self.build = resolvedBuild
    }

    /// Parses a version string.
    ///
    /// Supported separators are `.` and `_`. Wildcard components (`*`, `x`, `∞`)
    /// are accepted only as a trailing suffix.
    ///
    /// - Parameters:
    ///   - string: Version string to parse.
    ///   - ceiling: When `true`, missing components become unbounded.
    /// - Throws: `Semver.Error.invalidNumber` for malformed input.
    public init(_ string: String, ceiling: Bool = false) throws {
        let normalizedString = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedString.isEmpty else { throw Error.invalidNumber(string) }

        let components: [Component] = try normalizedString.split(
            maxSplits: 3, omittingEmptySubsequences: false,
            whereSeparator: { $0 == "." || $0 == "_" }
        ).map { rawComponent in
            let number = String(rawComponent).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !number.isEmpty else {
                throw Error.invalidNumber(string)
            }

            if number == "*" || number == "x" || number == "∞" { return .unbounded }
            guard let parsedNumber = UInt(number) else {
                throw Error.invalidNumber(number)
            }
            return .finite(parsedNumber)
        }

        guard !components.isEmpty else { throw Error.invalidNumber(string) }

        let major: Component? = components.first
        let minor: Component? = components.count > 1 ? components[1] : nil
        let patch: Component? = components.count > 2 ? components[2] : nil
        let build: Component? = components.count > 3 ? components[3] : nil

        try self.init(components: major, minor, patch, build, ceiling: ceiling)
    }

    // MARK: - Methods

    /// Returns a compact lower-bound representation.
    ///
    /// Trailing `.0` / `_0` components are omitted.
    public func shortformLower() -> String {
        if build != .finite(0) { return "\(major).\(minor).\(patch)_\(build)" }
        if patch != .finite(0) { return "\(major).\(minor).\(patch)" }
        if minor != .finite(0) { return "\(major).\(minor)" }
        return "\(major)"
    }

    /// Returns a compact upper-bound representation.
    ///
    /// Trailing unbounded components are omitted.
    public func shortformUpper() -> String {
        if build != .unbounded { return "\(major).\(minor).\(patch)_\(build)" }
        if patch != .unbounded { return "\(major).\(minor).\(patch)" }
        if minor != .unbounded { return "\(major).\(minor)" }
        return "\(major)"
    }

    /// Returns whether this version can represent a Java runtime version.
    ///
    /// Accepts legacy Java versions in the `1.0` ... `1.8` line and modern
    /// versions `9+`, while rejecting `0` and the unsupported transition range
    /// from `1.9` up to (but excluding) `9`.
    public var isValidJava: Bool {
        return Semver(0, ceiling: true) < self
            && (self < Semver(1, 9, 0, 0) || self >= Semver(9, 0, 0, 0))
    }

    // MARK: - Presets

    /// The zero version (`0.0.0_0`).
    public static let zero = Semver(0, 0, 0, 0)
    /// An entirely unbounded version (`∞.∞.∞_∞`).
    public static let infinite = Semver(ceiling: true)

    // MARK: - Error

    /// Parsing and range-validation errors.
    public enum Error: Swift.Error {
        /// The input contains an invalid version token.
        case invalidNumber(String)
        /// The lower bound is greater than the upper bound.
        case invalidRange(String, String)
    }
}

// MARK: - Extensions

extension Semver: Comparable {
    /// Lexicographic ordering across major, minor, patch, then build.
    public static func < (lhs: Semver, rhs: Semver) -> Bool {
        guard lhs.major == rhs.major else { return lhs.major < rhs.major }
        guard lhs.minor == rhs.minor else { return lhs.minor < rhs.minor }
        guard lhs.patch == rhs.patch else { return lhs.patch < rhs.patch }
        guard lhs.build == rhs.build else { return lhs.build < rhs.build }
        return false
    }
}

extension Semver: CustomStringConvertible {
    /// Full canonical representation: `major.minor.patch_build`.
    public var description: String {
        return "\(major).\(minor).\(patch)_\(build)"
    }
}

// MARK: - Range

extension Semver {
    /// Parses a range expression into lower and optional upper bounds.
    ///
    /// Supported formats:
    /// - `a.b.c` or `a.b.c_d` for exact/prefix ranges.
    /// - `a.b+` for open-ended ranges.
    /// - `a.b*` or `a.b.*` for bounded wildcard ranges.
    /// - `min;max` for explicit lower and upper bounds.
    ///
    /// - Parameter string: Range expression to parse.
    /// - Returns: A lower bound and an optional upper bound.
    /// - Throws: `Semver.Error` on malformed input or invalid ranges.
    static func parseRange(_ string: String) throws -> (lower: Semver, upper: Semver?) {
        let normalizedString = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedString.isEmpty else { throw Error.invalidNumber(string) }

        let minVersionString: String
        let maxVersionString: String?

        let splitVersionString = normalizedString.split(
            separator: ";", maxSplits: 1, omittingEmptySubsequences: false
        ).map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }

        guard !splitVersionString.contains(where: { $0.isEmpty }) else {
            throw Error.invalidNumber(string)
        }

        if splitVersionString.count == 1 {
            minVersionString = splitVersionString.first!
            maxVersionString = nil
        } else {
            minVersionString = splitVersionString.first!
            maxVersionString = splitVersionString.last!
        }

        let minVersion: Semver
        let maxVersion: Semver?

        if let maxVersionString {
            minVersion = try Semver(minVersionString)
            maxVersion = try Semver(maxVersionString, ceiling: true)

            guard let maxVersion, minVersion <= maxVersion else {
                throw Error.invalidRange(minVersionString, maxVersionString)
            }
        } else {
            if minVersionString.hasSuffix("+") {
                let strippedVersion = normalizeShorthandBase(String(minVersionString.dropLast(1)))
                minVersion = try Semver(strippedVersion)
                maxVersion = nil
            } else if minVersionString.hasSuffix("*") {
                let strippedVersion = normalizeShorthandBase(String(minVersionString.dropLast(1)))
                minVersion = try Semver(strippedVersion)
                maxVersion = try Semver(strippedVersion, ceiling: true)
            } else {
                minVersion = try Semver(minVersionString)
                maxVersion = try Semver(minVersionString, ceiling: true)
            }
        }
        return (lower: minVersion, upper: maxVersion)
    }

    /// Trims a shorthand base version after removing `+` or `*`.
    ///
    /// This removes trailing separators like `.` and `_` so forms such as
    /// `9.1.*` and `9.1.+` normalize to `9.1` before parsing.
    private static func normalizeShorthandBase(_ baseVersion: String) -> String {
        var normalized = baseVersion.trimmingCharacters(in: .whitespacesAndNewlines)

        while normalized.hasSuffix(".") || normalized.hasSuffix("_") {
            normalized.removeLast()
        }

        return normalized
    }

    /// Formats lower/upper bounds into a human-readable range string.
    ///
    /// The formatter prefers compact symbolic forms where possible (for example,
    /// `11`, `11.2`, or `11.2.3`) and falls back to a bounded interval when needed.
    static func formatRange(from lower: Semver?, to upper: Semver?) -> String {
        guard let upper else {
            if let lower { return "⩾ \(lower.shortformLower())" } else { return "*" }
        }
        guard let lower else { return "⩽ \(upper.shortformUpper())" }

        // exactly that version. Return including trailing .0.0_0 if required.
        if lower == upper { return lower.description }

        // exactly a major version: 11.0.0.0 – 11.X.X.X -> 11
        if let lowerMajor = lower.major.finiteValue,
            lower == Semver(lowerMajor),
            upper == Semver(lowerMajor, ceiling: true)
        {
            return String(lowerMajor)
        }

        // exactly a minor version: 11.2.0.0 -> 11.2
        if let lowerMajor = lower.major.finiteValue,
            let lowerMinor = lower.minor.finiteValue,
            lower == Semver(lowerMajor, lowerMinor),
            upper == Semver(lowerMajor, lowerMinor, ceiling: true)
        {
            return "\(lowerMajor).\(lowerMinor)"
        }

        // exactly a minor version: 11.2.3.0 -> 11.2.3
        if let lowerMajor = lower.major.finiteValue,
            let lowerMinor = lower.minor.finiteValue,
            let lowerPatch = lower.patch.finiteValue,
            lower == Semver(lowerMajor, lowerMinor, lowerPatch),
            upper == Semver(lowerMajor, lowerMinor, lowerPatch, ceiling: true)
        {
            return "\(lowerMajor).\(lowerMinor).\(lowerPatch)"
        }

        return "\(lower.shortformLower()) – \(upper.shortformUpper())"
    }
}
