//
//  JavaInfoPlist.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 26.05.26.
//
import Foundation

/// Reads Java-related configuration values from Info.plist with optional Oracle key fallback.
class JavaInfoPlist {

    /// Bundle used for Info.plist lookups.
    ///
    /// Defaults to `Bundle.main` in production and can be overridden by tests.
    static var infoBundle: Bundle = .main

    /// Returns the raw value for a Java-related key from Info.plist.
    ///
    /// Lookup order:
    /// 1. Java dictionary
    /// 2. JavaX dictionary
    /// 3. Top-level oracleKey (if provided)
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist key used as fallback.
    /// - Returns: The raw matching value, or nil when no entry is found.
    private static func getRawEntry(forJavaKey javaKey: String, oracleKey: String? = nil) -> Any? {
        if let value = (infoBundle.object(forInfoDictionaryKey: "Java") as? NSDictionary)?.object(
            forKey: javaKey)
        {
            return value
        }
        if let value = (infoBundle.object(forInfoDictionaryKey: "JavaX") as? NSDictionary)?.object(
            forKey: javaKey)
        {
            return value
        }
        if let oracleKey = oracleKey,
            let value = infoBundle.object(forInfoDictionaryKey: oracleKey)
        {
            return value
        }

        return nil
    }

    /// Returns a string entry with variable expansion applied.
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    /// - Returns: Expanded string value, or nil if not present or not a string.
    static func getEntry(forJavaKey javaKey: String, oracleKey: String? = nil) -> String? {
        return (getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? String)?
            .expandingVariables()
    }

    /// Returns a string-to-string map with variable expansion applied to each value.
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    /// - Returns: Expanded dictionary, or nil if not present or not a string map.
    static func getMap(forJavaKey javaKey: String, oracleKey: String? = nil) -> [String: String]? {
        return (getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? [String: String])?
            .mapValues { $0.expandingVariables() }
    }

    /// Returns a string list entry with variable expansion applied to each item.
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    /// - Returns: Expanded list, or nil if not present or not a string list.
    static func getList(forJavaKey javaKey: String, oracleKey: String? = nil) -> [String]? {
        return (getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? [String])?.map {
            $0.expandingVariables()
        }
    }

    /// Returns a list from either a list value or a delimited string entry.
    ///
    /// If the underlying value is a string list, it is returned directly (with expansion).
    /// Otherwise, if the value is a string, it is split using the provided separator predicate.
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    ///   - separator: Predicate that determines split boundaries in string values.
    /// - Returns: Expanded list, or nil if entry is missing or unsupported.
    static func getListFromEntry(
        forJavaKey javaKey: String, oracleKey: String? = nil,
        separatedWhere separator: (String.Element) -> Bool
    ) -> [String]? {
        return getList(forJavaKey: javaKey, oracleKey: oracleKey)
            ?? (getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? String)?.split(
                whereSeparator: { separator($0) }).filter({ !$0.isEmpty }).map(String.init).map {
                $0.expandingVariables()
            }
    }

    /// Returns a list from either a list value or a string split by a single character.
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    ///   - separator: Character used to split string values.
    /// - Returns: Expanded list, or nil if entry is missing or unsupported.
    static func getListFromEntry(
        forJavaKey javaKey: String, oracleKey: String? = nil, separatedBy separator: Character
    ) -> [String]? {
        return getListFromEntry(
            forJavaKey: javaKey, oracleKey: oracleKey, separatedWhere: { $0 == separator })
    }

    /// Returns a list from either a list value or a whitespace-delimited string.
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    /// - Returns: Expanded list, or nil if entry is missing or unsupported.
    static func getListFromEntrySeparatedBySpace(
        forJavaKey javaKey: String, oracleKey: String? = nil
    ) -> [String]? {
        return getListFromEntry(
            forJavaKey: javaKey, oracleKey: oracleKey, separatedWhere: \.isWhitespace)
    }

    /// Returns a boolean entry from Info.plist.
    ///
    /// Supports native Bool values and String values of "true"/"yes"/"1" (case-insensitive) and "false"/"no"/"0".
    ///
    ///
    ///
    /// - Parameters:
    ///   - javaKey: Key to resolve inside Java and JavaX dictionaries.
    ///   - oracleKey: Optional top-level Info.plist fallback key.
    /// - Returns: Parsed boolean value, or nil when missing.
    static func getBool(forJavaKey javaKey: String, oracleKey: String? = nil) -> Bool? {
        if let value = getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? Bool {
            return value
        } else if let value = getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? Int {
            return value > 0
        } else if let value = getRawEntry(forJavaKey: javaKey, oracleKey: oracleKey) as? String {
            if ["true", "yes", "1"].contains(value.lowercased()) {
                return true
            } else if ["false", "no", "0"].contains(value.lowercased()) {
                return false
            }
        }
        return nil
    }
}
