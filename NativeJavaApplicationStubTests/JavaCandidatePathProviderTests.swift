//
//  JavaCandidatePathProviderTests.swift
//  NativeJavaApplicationStubTests
//

import Foundation
import Testing

@testable import NativeJavaApplicationStub

struct JavaCandidatePathProviderTests {
    @Test func listProvider_compactsNilAndPreservesOrder() {
        let provider = ListJavaCandidatePathProvider(name: "test") {
            ["/a/bin/java", nil, "/b/bin/java", nil, "/c/bin/java"]
        }

        let iterator = provider.getJavaCandidatePaths()
        #expect(iterator?.next() == "/a/bin/java")
        #expect(iterator?.next() == "/b/bin/java")
        #expect(iterator?.next() == "/c/bin/java")
        #expect(iterator?.next() == nil)
    }

    @Test func installDirProvider_returnsNilWhenFolderMissing() {
        let provider = InstallDirJavaCandidatePathProvider(
            name: "missing", path: "/tmp/does-not-exist-\(UUID().uuidString)")

        #expect(provider.getJavaCandidatePaths() == nil)
    }

    @Test func installDirProvider_buildsSortedCandidatePaths() throws {
        let temporaryRoot = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        let rootPath = temporaryRoot.path
        try FileManager.default.createDirectory(
            at: temporaryRoot, withIntermediateDirectories: true)

        defer {
            try? FileManager.default.removeItem(at: temporaryRoot)
        }

        try FileManager.default.createDirectory(
            atPath: rootPath.appending(pathComponent: "zulu-21"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            atPath: rootPath.appending(pathComponent: "adoptium-17"),
            withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            atPath: rootPath.appending(pathComponent: "corretto-11"),
            withIntermediateDirectories: true)

        let provider = InstallDirJavaCandidatePathProvider(name: "test", path: rootPath)
        let iterator = provider.getJavaCandidatePaths()
        let actual = [iterator?.next(), iterator?.next(), iterator?.next()].compactMap { $0 }

        let expected = [
            "adoptium-17",
            "corretto-11",
            "zulu-21",
        ].map { rootPath.appending(pathComponent: $0).appending(pathComponent: "bin/java") }

        #expect(actual == expected)
        #expect(iterator?.next() == nil)
    }
}
