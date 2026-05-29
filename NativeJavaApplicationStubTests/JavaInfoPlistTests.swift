//
//  JavaInfoPlistTests.swift
//  NativeJavaApplicationStubTests
//

import Foundation
import Testing

@testable import NativeJavaApplicationStub

private func makeBundle(withInfoDictionary dictionary: [String: Any]) throws -> Bundle {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
        "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
    let bundleURL = root.appendingPathComponent("JavaInfoPlistTest.bundle", isDirectory: true)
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

@Suite(.serialized)
struct JavaInfoPlistTests {
    @Test func entry_prefersJavaOverJavaXOverOracleFallback() throws {
        let bundle = try makeBundle(withInfoDictionary: [
            "Java": ["MainClass": "java.main"],
            "JavaX": ["MainClass": "javax.main"],
            "JVMMainClassName": "oracle.main",
        ])

        let previousBundle = JavaInfoPlist.infoBundle
        JavaInfoPlist.infoBundle = bundle
        defer { JavaInfoPlist.infoBundle = previousBundle }

        let mainClass = JavaInfoPlist.getEntry(
            forJavaKey: "MainClass", oracleKey: "JVMMainClassName")
        #expect(mainClass == "java.main")
    }

    @Test func entry_usesOracleFallbackWhenJavaAndJavaXMissing() throws {
        let bundle = try makeBundle(withInfoDictionary: [
            "Java": ["MainClass": "java.main"],
            "JavaX": ["MainClass": "javax.main"],
            "JVMSplashFile": "fallback-splash.png",
        ])

        let previousBundle = JavaInfoPlist.infoBundle
        JavaInfoPlist.infoBundle = bundle
        defer { JavaInfoPlist.infoBundle = previousBundle }

        let splashFile = JavaInfoPlist.getEntry(
            forJavaKey: "SplashFile", oracleKey: "JVMSplashFile")
        #expect(splashFile == "fallback-splash.png")
    }

    @Test func list_expandsVariablesFromClasspathArray() throws {
        let bundle = try makeBundle(withInfoDictionary: [
            "JavaX": ["ClassPath": ["$USER_HOME/lib/*"]]
        ])

        let previousBundle = JavaInfoPlist.infoBundle
        JavaInfoPlist.infoBundle = bundle
        defer { JavaInfoPlist.infoBundle = previousBundle }

        let classPath = JavaInfoPlist.getList(forJavaKey: "ClassPath")
        #expect(classPath == ["\(NSHomeDirectory())/lib/*"])
    }

    @Test func listFromEntry_splitsSpaceSeparatedPropertiesString() throws {
        let bundle = try makeBundle(withInfoDictionary: [
            "JavaX": ["Properties": "  -Dkey=value   -Dkey2=value\n-Dkey3=value  "]
        ])

        let previousBundle = JavaInfoPlist.infoBundle
        JavaInfoPlist.infoBundle = bundle
        defer { JavaInfoPlist.infoBundle = previousBundle }

        let properties = JavaInfoPlist.getListFromEntrySeparatedBySpace(forJavaKey: "Properties")
        #expect(properties == ["-Dkey=value", "-Dkey2=value", "-Dkey3=value"])
    }

    @Test func map_returnsNilWhenUnderlyingValueIsNotDictionary() throws {
        let bundle = try makeBundle(withInfoDictionary: [
            "JavaX": ["Properties": "-Dk=v"]
        ])

        let previousBundle = JavaInfoPlist.infoBundle
        JavaInfoPlist.infoBundle = bundle
        defer { JavaInfoPlist.infoBundle = previousBundle }

        #expect(JavaInfoPlist.getMap(forJavaKey: "Properties") == nil)
    }

    @Test func bool_parsesNativeBoolAndStringAndDefaultsToFalse() throws {
        let bundle = try makeBundle(withInfoDictionary: [
            "JavaX": [
                "StartOnMainThread": true,
                "UseHeadless": "YES",
            ],
            "OracleBool": "true",
        ])

        let previousBundle = JavaInfoPlist.infoBundle
        JavaInfoPlist.infoBundle = bundle
        defer { JavaInfoPlist.infoBundle = previousBundle }
        #expect(JavaInfoPlist.getBool(forJavaKey: "StartOnMainThread") == true)
        #expect(JavaInfoPlist.getBool(forJavaKey: "UseHeadless") == true)
        #expect(JavaInfoPlist.getBool(forJavaKey: "Missing", oracleKey: "OracleBool") == true)
        #expect(JavaInfoPlist.getBool(forJavaKey: "Missing") == nil)
    }
}
