//
//  ShellTests.swift
//  NativeJavaApplicationStubTests
//

import Foundation
import Testing

@testable import NativeJavaApplicationStub

struct ShellTests {
    @Test func shell_combinesStdoutAndStderr() {
        let output = shell("/bin/sh", "-c", "printf 'out'; printf 'err' 1>&2")

        #expect(output != nil)
        #expect(output!.contains("out"))
        #expect(output!.contains("err"))
    }

    @Test func shell_returnsNilWhenLaunchPathIsInvalid() {
        let output = shell("/path/that/does/not/exist")
        #expect(output == nil)
    }

    @Test func shellOutputting_returnsFailureCodeWhenLaunchPathIsInvalid() {
        let exitCode = shellOutputting("/path/that/does/not/exist", [])
        #expect(exitCode == 1)
    }

    @Test func shell_usesProvidedWorkingDirectory() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let requestedPath = tempDir.path
        let privatePrefixedPath =
            requestedPath.hasPrefix("/private")
            ? requestedPath : "/private\(requestedPath)"

        let output = shell("/bin/pwd", "-P", in: tempDir.path)
        #expect(output != nil)
        let actualPath = output!.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(actualPath == requestedPath || actualPath == privatePrefixedPath)
    }

    @Test func shellOutputting_usesProvidedWorkingDirectory() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(
            "NativeJavaApplicationStubTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let requestedPath = tempDir.path
        let privatePrefixedPath =
            requestedPath.hasPrefix("/private")
            ? requestedPath : "/private\(requestedPath)"

        let exitCode = shellOutputting(
            "/bin/sh",
            [
                "-c",
                "[ \"$(pwd -P)\" = \"$1\" ] || [ \"$(pwd -P)\" = \"$2\" ]",
                "sh",
                requestedPath,
                privatePrefixedPath,
            ],
            in: tempDir.path
        )

        #expect(exitCode == 0)
    }
}
