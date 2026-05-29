//
//  JavaVersionParsingTests.swift
//  NativeJavaApplicationStubTests
//

import Testing

@testable import NativeJavaApplicationStub

struct JavaVersionParsingTests {
    @Test func extract_prefersJavaVersion() throws {
        let output = """
                Picked up JAVA_TOOL_OPTIONS: \"-Dfoo=bar\"
                Property settings:
                    java.version = 17.0.10+7
                    java.specification.version = 17
            """

        let extracted = try Java.extractVersionString(fromVersionQueryOutput: output)
        #expect(extracted == "17.0.10+7")
    }

    @Test func extract_fallsBackToSpecificationVersion() throws {
        let output = """
                Property settings:
                    java.specification.version = 21
            """

        let extracted = try Java.extractVersionString(fromVersionQueryOutput: output)
        #expect(extracted == "21")
    }

    @Test func extract_skipsEmptyPreferredProperty() throws {
        let output = """
                Property settings:
                    java.version =
                    java.specification.version = 22
            """

        let extracted = try Java.extractVersionString(fromVersionQueryOutput: output)
        #expect(extracted == "22")
    }

    @Test func extract_usesFirstMatchingProperty() throws {
        let output = """
                Property settings:
                    java.version = 17.0.9
                    java.version = 17.0.10
            """

        let extracted = try Java.extractVersionString(fromVersionQueryOutput: output)
        #expect(extracted == "17.0.9")
    }

    @Test func extract_failsWhenPropertiesMissing() {
        let output = "openjdk version \"17.0.10\" 2024-01-16"

        #expect(throws: Java.Error.self) {
            _ = try Java.extractVersionString(fromVersionQueryOutput: output)
        }
    }

    @Test func normalize_handlesBuildAndPrereleaseSuffixes() throws {
        #expect(try Java.normalizeVersionForSemver("17.0.10+7") == "17.0.10")
        #expect(try Java.normalizeVersionForSemver("21-ea") == "21")
        #expect(try Java.normalizeVersionForSemver("1.8.0_382-b05") == "1.8.0_382")
        #expect(try Java.normalizeVersionForSemver("\"11.0.22\"") == "11.0.22")
        #expect(try Java.normalizeVersionForSemver("'11.0.23'") == "11.0.23")
        #expect(try Java.normalizeVersionForSemver("build-foo-99") == "99")
    }

    @Test func normalize_failsForNonNumericVersion() {
        #expect(throws: Java.Error.self) {
            _ = try Java.normalizeVersionForSemver("ea")
        }
    }
}
