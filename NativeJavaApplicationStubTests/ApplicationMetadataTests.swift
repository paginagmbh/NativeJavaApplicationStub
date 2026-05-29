//
//  ApplicationMetadataTests.swift
//  NativeJavaApplicationStubTests
//

import Foundation
import Testing

@testable import NativeJavaApplicationStub

private func makeAppMetadataBundle(withInfoDictionary dictionary: [String: Any]) throws -> Bundle {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
        "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
    let bundleURL = root.appendingPathComponent("ApplicationMetadataTest.bundle", isDirectory: true)
    let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
    let infoPlistURL = contentsURL.appendingPathComponent("Info.plist")

    try FileManager.default.createDirectory(at: contentsURL, withIntermediateDirectories: true)
    let plistData = try PropertyListSerialization.data(
        fromPropertyList: dictionary,
        format: .xml,
        options: 0
    )
    try plistData.write(to: infoPlistURL)

    guard let bundle = Bundle(path: bundleURL.path) else {
        throw CocoaError(.fileReadCorruptFile)
    }

    return bundle
}

struct ApplicationMetadataTests {
    // Verifies display name takes precedence over bundle name, with fallback when absent.
    @Test func appName_prefersDisplayNameThenFallsBackToBundleName() throws {
        let withDisplayName = try makeAppMetadataBundle(withInfoDictionary: [
            "CFBundleDisplayName": "Display App",
            "CFBundleName": "Bundle App",
        ])
        #expect(resolvedAppName(in: withDisplayName) == "Display App")

        let withBundleNameOnly = try makeAppMetadataBundle(withInfoDictionary: [
            "CFBundleName": "Bundle App"
        ])
        #expect(resolvedAppName(in: withBundleNameOnly) == "Bundle App")
    }

    // Ensures whitespace-only app name values are treated as missing.
    @Test func appName_trimsAndReturnsNilForBlankValues() throws {
        let blankValues = try makeAppMetadataBundle(withInfoDictionary: [
            "CFBundleDisplayName": "   ",
            "CFBundleName": "\n\t",
        ])

        #expect(resolvedAppName(in: blankValues) == nil)
    }

    // Confirms icon names get a .icns suffix unless one is already present.
    @Test func appIconFileName_appendsIcnsAndPreservesExistingSuffix() throws {
        let withoutSuffix = try makeAppMetadataBundle(withInfoDictionary: [
            "CFBundleIconFile": "AppIcon"
        ])
        #expect(resolvedAppIconFileName(in: withoutSuffix) == "AppIcon.icns")

        let withSuffix = try makeAppMetadataBundle(withInfoDictionary: [
            "CFBundleIconFile": "MyIcon.icns"
        ])
        #expect(resolvedAppIconFileName(in: withSuffix) == "MyIcon.icns")
    }

    // Verifies missing or blank icon values resolve to nil.
    @Test func appIconFileName_returnsNilForMissingOrBlank() throws {
        let missing = try makeAppMetadataBundle(withInfoDictionary: [:])
        #expect(resolvedAppIconFileName(in: missing) == nil)

        let blank = try makeAppMetadataBundle(withInfoDictionary: [
            "CFBundleIconFile": "   "
        ])
        #expect(resolvedAppIconFileName(in: blank) == nil)
    }
}
