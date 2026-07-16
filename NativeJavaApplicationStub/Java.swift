//
//  Java.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 27.05.26.
//

import Foundation

/// Represents a discovered Java executable and its parsed runtime version.
class Java {
    /// Absolute path to the Java executable.
    let path: String
    /// Parsed Java version used for range matching.
    let version: Semver

    /// Validates the Java executable path and resolves its version.
    ///
    /// Version lookup uses `-XshowSettings:properties -version` and extracts
    /// `java.version` (or `java.specification.version` as fallback).
    ///
    /// - Parameter path: Absolute path to the Java executable.
    /// - Throws: `Java.Error` when path validation or version detection fails.
    init(path: String) throws {
        self.path = path

        guard FileManager.default.fileExists(atPath: self.path) else {
            throw Error.invalidPath("\(self.path) does not exist.")
        }

        guard FileManager.default.isExecutableFile(atPath: self.path) else {
            throw Error.invalidPath("\(self.path) is not executable.")
        }

        // Determine Java version from stable JVM properties instead of banner text.
        let versionQueryResult = try Java.runVersionQuery(javaPath: self.path)
        guard versionQueryResult.exitCode == 0 else {
            throw Error.cannotDetermineVersion(
                "Java version query failed with exit code \(versionQueryResult.exitCode):\n"
                    + versionQueryResult.output)
        }

        let rawVersionString: String
        do {
            rawVersionString = try Java.extractVersionString(
                fromVersionQueryOutput: versionQueryResult.output)
        } catch {
            throw Error.cannotDetermineVersion(
                "Cannot find java.version or java.specification.version in Java properties output:\n"
                    + versionQueryResult.output)
        }

        let normalizedVersionString: String
        do {
            normalizedVersionString = try Java.normalizeVersionForSemver(rawVersionString)
        } catch {
            throw Error.cannotDetermineVersion(
                "Cannot normalize Java version '\(rawVersionString)' for Semver parsing: \(error.localizedDescription)"
            )
        }

        do {
            self.version = try Semver(normalizedVersionString)
        } catch {
            throw Error.cannotDetermineVersion(
                "Cannot parse Java version '\(normalizedVersionString)' (raw: '\(rawVersionString)'): \(error.localizedDescription)"
            )
        }
    }

    // MARK: - Version Parsing

    /// Extracts Java version string from JVM properties output.
    ///
    /// Prefers `java.version` and falls back to `java.specification.version`.
    ///
    /// - Parameter output: Combined output of the version query.
    /// - Returns: Raw version string reported by Java.
    /// - Throws: `Java.Error.cannotDetermineVersion` when no known key is present.
    static func extractVersionString(fromVersionQueryOutput output: String) throws -> String {
        for key in ["java.version", "java.specification.version"] {
            if let value = propertyValue(forKey: key, in: output) {
                return value
            }
        }
        throw Error.cannotDetermineVersion("Version property is missing.")
    }

    /// Normalizes a Java version token into a Semver-compatible numeric prefix.
    ///
    /// Examples:
    /// - `17.0.10+7` -> `17.0.10`
    /// - `21-ea` -> `21`
    /// - `1.8.0_382-b05` -> `1.8.0_382`
    ///
    /// - Parameter rawVersion: Raw version text from JVM properties.
    /// - Returns: A normalized version suitable for `Semver` parsing.
    /// - Throws: `Java.Error.cannotDetermineVersion` when no numeric prefix exists.
    static func normalizeVersionForSemver(_ rawVersion: String) throws -> String {
        let dequoted =
            rawVersion
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))

        // Matches: 17, 17.0.10, 1.8.0_382
        let pattern = #"\d+(?:[._]\d+)*"#
        guard let range = dequoted.range(of: pattern, options: .regularExpression) else {
            throw Error.cannotDetermineVersion(
                "No numeric version component found in '\(rawVersion)'.")
        }

        return String(dequoted[range])
    }

    /// Runs a Java process that prints JVM properties and version information.
    ///
    /// - Parameter javaPath: Absolute path to the Java executable.
    /// - Returns: Combined process output and process exit code.
    /// - Throws: `Java.Error.cannotDetermineVersion` when process launch fails.
    private static func runVersionQuery(javaPath: String) throws -> (
        output: String, exitCode: Int32
    ) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: javaPath)
        task.arguments = ["-XshowSettings:properties", "-version"]
        task.environment = defaultShellEnvironment ?? ProcessInfo.processInfo.environment

        let combinedPipe = Pipe()
        task.standardOutput = combinedPipe
        task.standardError = combinedPipe

        let output: Data
        do {
            try task.run()
            output = combinedPipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
        } catch {
            throw Error.cannotDetermineVersion(
                "Cannot launch Java version query: \(error.localizedDescription)")
        }

        let decodedOutput = String(data: output, encoding: .utf8) ?? ""
        return (output: decodedOutput, exitCode: task.terminationStatus)
    }

    /// Reads a single `key = value` style property from command output.
    ///
    /// - Parameters:
    ///   - key: Property name to locate.
    ///   - output: Text output containing property lines.
    /// - Returns: Trimmed property value, or `nil` when not found.
    private static func propertyValue(forKey key: String, in output: String) -> String? {
        for line in output.split(whereSeparator: \.isNewline) {
            let trimmedLine = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
            let split = trimmedLine.split(
                separator: "=", maxSplits: 1, omittingEmptySubsequences: false
            )

            guard split.count == 2 else { continue }

            let candidateKey = String(split[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard candidateKey == key else { continue }

            let value = String(split[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }

            return value
        }

        return nil
    }

    // MARK: - Execution

    /// Builds argument list for launching the Java main class.
    ///
    /// - Returns: Fully flattened command-line argument list.
    func getArguments(
        mainClass: String, classPath: [String]?, splashFile: String?, properties: [String: String]?,
        jvmOptions: [String]?, startOnMainThread: Bool?, mainArguments: [String]?,
        originalCommandLineArguments: [String]?
    ) -> [String] {
        // Resolve splash file path (with full path via Bundle)
        let splashArg = splashFile.flatMap {
            Bundle.main.path(forResource: $0, ofType: nil).map { "-splash:\($0)" }
        }

        let iconArg = (Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String)
            .flatMap { iconName -> String? in
                let trimmedName = iconName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedName.isEmpty, let resourcePath = Bundle.main.resourcePath else {
                    return nil
                }
                let iconPath = (resourcePath as NSString).appendingPathComponent(trimmedName)
                return "-Xdock:icon=\(iconPath)"
            }

        let nameArg = appName.map { "-Xdock:name=\($0)" }

        let components: [[String?]?] = [
            classPath == nil || classPath!.isEmpty
                ? [] : ["-cp", "\(classPath!.joined(separator: ":"))"],
            [splashArg],
            [iconArg],
            [nameArg],
            properties?.map { "-D\($0.key)=\($0.value)" },
            jvmOptions,
            startOnMainThread == true ? ["-XstartOnFirstThread"] : [],
            [mainClass],
            mainArguments,
            originalCommandLineArguments,
        ]

        return
            components
            .compactMap { $0 }  // remove arrays that are nil
            .flatMap { $0 }  // join arrays
            .compactMap { $0 }  // remove nil entries
    }

    /// Executes the Java process and exits this launcher with the same code.
    ///
    /// - Note: This method does not return because it terminates the process
    ///   after the Java child process exits.
    func execute(
        workingDirectory: String?, mainClass: String, classPath: [String]?, splashFile: String?,
        properties: [String: String]?, jvmOptions: [String]?, startOnMainThread: Bool?,
        mainArguments: [String]?, originalCommandLineArguments: [String]?
    ) {
        let arguments = getArguments(
            mainClass: mainClass, classPath: classPath, splashFile: splashFile,
            properties: properties, jvmOptions: jvmOptions, startOnMainThread: startOnMainThread,
            mainArguments: mainArguments, originalCommandLineArguments: originalCommandLineArguments
        )
        NSLog(
            "Executing: \(path) with arguments: \(arguments)\nWorking directory: \(workingDirectory ?? ".")"
        )
        let exitCode = shellOutputting(path, arguments, in: workingDirectory, defaultEnv: true)
        exit(exitCode)
    }

    // MARK: - Error

    /// Errors thrown while validating Java executable and resolving version.
    enum Error: Swift.Error {
        /// Provided Java executable path does not exist or is not executable.
        case invalidPath(String)
        /// Java version could not be queried, extracted, normalized, or parsed.
        case cannotDetermineVersion(String)
    }
}
