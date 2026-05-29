//
//  NativeJavaApplicationStub.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 22.05.26.
//

import AppKit

@main
/// Native macOS launcher that discovers a matching Java runtime and starts the configured Java main class.
struct NativeJavaApplicationStub {
    /// Reads launch configuration from `Info.plist`, resolves a suitable Java executable,
    /// and starts the Java application.
    ///
    /// Exit codes:
    /// - `2`: `MainClass` is missing in configuration.
    /// - `3`: No suitable Java runtime was found.
    /// - `4`: Configured JVM version range could not be parsed.
    ///
    /// - Throws: Propagates unexpected startup errors that occur before controlled exits.
    static func main() throws {
        // Read configuration keys
        let workingDirectory: String? = JavaInfoPlist.getEntry(forJavaKey: "WorkingDirectory")
        let mainClass: String? = JavaInfoPlist.getEntry(
            forJavaKey: "MainClass", oracleKey: "JVMMainClassName")
        let splashFile: String? = JavaInfoPlist.getEntry(
            forJavaKey: "SplashFile", oracleKey: "JVMSplashFile")
        let properties: [String: String]? =
            JavaInfoPlist.getMap(forJavaKey: "Properties", oracleKey: "JVMOptions")
            ?? JavaInfoPlist.getListFromEntrySeparatedBySpace(
                forJavaKey: "Properties", oracleKey: "JVMOptions")?.reduce(into: [String: String]())
        { dict, pair in
            // Support legacy "-Dkey=value" style entries by converting them into a plain map.
            let parts = pair.split(
                separator: "=", maxSplits: 1, omittingEmptySubsequences: false
            ).map(String.init)
            if parts.count == 2, parts[0].starts(with: "-D") {
                dict[String(parts[0].dropFirst(2))] = parts[1]
            } else {
                NSLog("Invalid property pair: \(pair)")
            }
        }
        let classPath: [String]? =
            JavaInfoPlist.getList(forJavaKey: "ClassPath", oracleKey: "JVMClassPath")
            ?? JavaInfoPlist.getListFromEntry(
                forJavaKey: "ClassPath", oracleKey: "JVMClassPath", separatedBy: ":")
        let jvmOptions: [String]? = JavaInfoPlist.getListFromEntrySeparatedBySpace(
            forJavaKey: "VMOptions", oracleKey: "JVMDefaultOptions")
        let startOnMainThread: Bool? = JavaInfoPlist.getBool(forJavaKey: "StartOnMainThread")
        let mainArguments: [String]? =
            JavaInfoPlist.getList(forJavaKey: "Arguments", oracleKey: "JVMArguments")
            ?? JavaInfoPlist.getListFromEntrySeparatedBySpace(
                forJavaKey: "Arguments", oracleKey: "JVMArguments")
        let jvmRawVersion: String? = JavaInfoPlist.getEntry(
            forJavaKey: "JVMVersion", oracleKey: "JVMVersions")

        // ensure required arguments are present

        guard let mainClass else {
            Popup.error(title: "MainClass is not defined", message: "In the Info.plist")
            exit(2)
        }

        // compute derived data

        let jvmMinVersion: Semver?
        let jvmMaxVersion: Semver?
        if let jvmRawVersion {
            do {
                // Parse optional semver range so provider lookups can filter candidate runtimes.
                let parseResult = try Semver.parseRange(jvmRawVersion)
                jvmMinVersion = parseResult.lower
                jvmMaxVersion = parseResult.upper
            } catch {
                Popup.error(
                    title: Localization.preferred.errorLaunchingAppName,
                    message: "JVM version format is invalid: \(jvmRawVersion)", error: error)
                exit(4)
            }
        } else {
            jvmMinVersion = nil
            jvmMaxVersion = nil
        }

        // validate that these are real java versions
        if let jvmMinVersion, !jvmMinVersion.isValidJava {
            Popup.error(
                title: Localization.preferred.errorLaunchingAppName,
                message:
                    "JVM version format is invalid: \(jvmRawVersion ?? "").\n"
                    + "Java versions must be in the legacy 1.x format for Java 8 and below, or 9+ format for Java 9 and above."
            )
            exit(4)
        }
        if let jvmMaxVersion, !jvmMaxVersion.isValidJava {
            Popup.error(
                title: Localization.preferred.errorLaunchingAppName,
                message:
                    "JVM version format is invalid: \(jvmRawVersion ?? "").\n"
                    + "Java versions must be in the legacy 1.x format for Java 8 and below, or 9+ format for Java 9 and above."
            )
            exit(4)
        }

        NSLog("JVM Version range: \(Semver.formatRange(from: jvmMinVersion, to: jvmMaxVersion))")

        // find matching java
        let javaCandidatePathProviders: [JavaCandidatePathProvider] = [
            // Try most explicit/portable sources first, then platform/vendor-specific fallbacks.
            .javaHome,
            .path,
            .libexecJavaHome,
            .vanillaSdkman,
            .brewSdkman,
            .oracleJRE,
            .appleJRE,
        ]

        guard
            let java: Java = javaCandidatePathProviders.lazy.compactMap({
                javaCandidatePathProvider in
                NSLog("Searching using '\(javaCandidatePathProvider.name)' …")
                // Each provider yields matching candidates ordered by preference; take its best one.
                return javaCandidatePathProvider.getJavas(from: jvmMinVersion, to: jvmMaxVersion)
                    .next()
            }).first  // Use the first provider that can produce a valid Java runtime.
        else {
            Popup.error(
                title: Localization.preferred.errorLaunchingAppName,
                message: String(
                    format: Localization.preferred.noSuitableJava,
                    Semver.formatRange(from: jvmMinVersion, to: jvmMaxVersion)),
                additionalButton: (
                    name: Localization.preferred.javaDownload,
                    action: {
                        guard let url = URL(string: "https://adoptium.net") else {
                            NSLog("Invalid URL for Java download page.")
                            return
                        }
                        NSWorkspace.shared.open(url)
                    }
                ))
            exit(3)
        }
        NSLog("\(java.path): Matches version range, using this one.")

        java.execute(
            workingDirectory: workingDirectory, mainClass: mainClass, classPath: classPath,
            splashFile: splashFile, properties: properties, jvmOptions: jvmOptions,
            startOnMainThread: startOnMainThread, mainArguments: mainArguments,
            originalCommandLineArguments: Array(CommandLine.arguments.dropFirst()))
    }
}
