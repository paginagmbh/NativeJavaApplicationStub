//
//  JavaRuntimeTests.swift
//  NativeJavaApplicationStubTests
//

import Foundation
import Testing

@testable import NativeJavaApplicationStub

private func makeFakeJavaBinary(at path: URL, output: String, exitCode: Int = 0) throws {
    let script = """
        #!/bin/sh
        cat <<'EOF' >&2
        \(output)
        EOF
        exit \(exitCode)
        """

    try script.write(to: path, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path.path)
}

struct JavaRuntimeTests {
    @Test func init_failsWhenPathIsNotExecutable() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let fileURL = root.appendingPathComponent("not-executable")
        try "echo hi".write(to: fileURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o644], ofItemAtPath: fileURL.path)

        #expect(throws: Java.Error.self) {
            _ = try Java(path: fileURL.path)
        }
    }

    @Test func init_failsWhenVersionQueryReturnsNonZeroExitCode() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let javaPath = root.appendingPathComponent("java")
        try makeFakeJavaBinary(at: javaPath, output: "query failed", exitCode: 7)

        #expect(throws: Java.Error.self) {
            _ = try Java(path: javaPath.path)
        }
    }

    @Test func init_failsWhenVersionPropertiesAreMissing() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let javaPath = root.appendingPathComponent("java")
        try makeFakeJavaBinary(
            at: javaPath,
            output: "openjdk version \"17.0.10\" 2024-01-16",
            exitCode: 0
        )

        #expect(throws: Java.Error.self) {
            _ = try Java(path: javaPath.path)
        }
    }

    @Test func init_failsWhenNormalizedVersionCannotBeParsedBySemver() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let javaPath = root.appendingPathComponent("java")
        try makeFakeJavaBinary(
            at: javaPath,
            output: """
                    Property settings:
                        java.version = 184467440737095516160
                """,
            exitCode: 0
        )

        #expect(throws: Java.Error.self) {
            _ = try Java(path: javaPath.path)
        }
    }

    @Test func provider_getJavasSkipsMissingAndInvalidCandidates() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let missingPath = root.appendingPathComponent("missing-java").path
        let invalidJava = root.appendingPathComponent("invalid-java")
        let validJava = root.appendingPathComponent("valid-java")

        try makeFakeJavaBinary(at: invalidJava, output: "openjdk version \"17.0.10\" 2024-01-16")
        try makeFakeJavaBinary(
            at: validJava,
            output: """
                    Property settings:
                        java.version = 21.0.2+13
                """)

        let provider = ListJavaCandidatePathProvider(name: "test") {
            [missingPath, invalidJava.path, validJava.path]
        }

        let iterator = provider.getJavas()
        let java = iterator.next()

        #expect(java?.path == validJava.path)
        #expect(java?.version == Semver(21, 0, 2, 0))
        #expect(iterator.next() == nil)
    }

    @Test func provider_getJavasFiltersInclusiveVersionRange() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let java11 = root.appendingPathComponent("java11")
        let java17 = root.appendingPathComponent("java17")
        let java21 = root.appendingPathComponent("java21")

        try makeFakeJavaBinary(
            at: java11,
            output: """
                    Property settings:
                        java.version = 11.0.22+7
                """)
        try makeFakeJavaBinary(
            at: java17,
            output: """
                    Property settings:
                        java.version = 17.0.10+7
                """)
        try makeFakeJavaBinary(
            at: java21,
            output: """
                    Property settings:
                        java.version = 21.0.2+13
                """)

        let provider = ListJavaCandidatePathProvider(name: "test") {
            [java11.path, java17.path, java21.path]
        }

        let iterator = provider.getJavas(from: Semver(17), to: Semver(17, ceiling: true))

        #expect(iterator.next()?.version == Semver(17, 0, 10, 0))
        #expect(iterator.next() == nil)
    }

    @Test func java_getArgumentsBuildsExpectedOrderAndFlags() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let javaPath = root.appendingPathComponent("java")
        try makeFakeJavaBinary(
            at: javaPath,
            output: """
                    Property settings:
                        java.version = 17.0.10+7
                """)

        let java = try Java(path: javaPath.path)

        let arguments = java.getArguments(
            mainClass: "com.example.Main",
            classPath: ["a.jar", "b.jar"],
            splashFile: "missing.png",
            properties: ["k": "v"],
            jvmOptions: ["-Xmx1g"],
            startOnMainThread: true,
            mainArguments: ["arg1"],
            originalCommandLineArguments: ["--from-launcher"]
        )

        #expect(arguments.contains("-cp"))
        #expect(arguments.contains("a.jar:b.jar"))
        #expect(arguments.contains("-Dk=v"))
        #expect(arguments.contains("-Xmx1g"))
        #expect(arguments.contains("-XstartOnFirstThread"))
        #expect(arguments.contains(where: { $0.hasPrefix("-splash:") }) == false)

        let mainClassIndex = arguments.firstIndex(of: "com.example.Main")
        let appArgIndex = arguments.firstIndex(of: "arg1")
        let launcherArgIndex = arguments.firstIndex(of: "--from-launcher")

        #expect(mainClassIndex != nil)
        #expect(appArgIndex != nil)
        #expect(launcherArgIndex != nil)
        #expect(mainClassIndex! < appArgIndex!)
        #expect(appArgIndex! < launcherArgIndex!)
    }

    @Test func java_getArgumentsOmitsClasspathWhenEmpty() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let javaPath = root.appendingPathComponent("java")
        try makeFakeJavaBinary(
            at: javaPath,
            output: """
                    Property settings:
                        java.version = 17.0.10+7
                """)

        let java = try Java(path: javaPath.path)

        let arguments = java.getArguments(
            mainClass: "com.example.Main",
            classPath: [],
            splashFile: nil,
            properties: nil,
            jvmOptions: nil,
            startOnMainThread: false,
            mainArguments: nil,
            originalCommandLineArguments: nil
        )

        #expect(arguments.contains("-cp") == false)
        #expect(arguments.contains("com.example.Main"))
    }
}
