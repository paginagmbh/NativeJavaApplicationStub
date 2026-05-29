//
//  JavaCandidatePathProvider.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 28.05.26.
//

import Foundation

/// Provides candidate paths for Java executables to probe and validate.
protocol JavaCandidatePathProvider {
    /// Human-readable name for the provider.
    var name: String { get }

    /// Returns candidate paths that may point to Java executables.
    ///
    /// - Returns: An iterator of candidate executable paths, or `nil` when the provider has no candidates.
    func getJavaCandidatePaths() -> AnyIterator<String>?
}

// MARK: - Filtering

extension JavaCandidatePathProvider {
    /// Resolves all existing Java candidates from the provider.
    ///
    /// Each candidate is checked for existence and then validated by creating a `Java` instance.
    ///
    /// - Returns: An iterator of valid `Java` instances.
    func getJavas() -> AnyIterator<Java> {
        guard let candidates = getJavaCandidatePaths() else {
            return AnyIterator([].makeIterator())
        }
        let iterator = candidates.makeIterator()
        return AnyIterator {
            while let path = iterator.next() {
                if FileManager.default.fileExists(atPath: path) {
                    do {
                        return try Java(path: path)
                    } catch {
                        NSLog("Cannot locate Java at \(path): \(error.localizedDescription)")
                    }
                } else {
                    NSLog("\(path): Does not exist.")
                }
            }
            return nil
        }
    }

    /// Resolves Java candidates and filters them by version range.
    ///
    /// - Parameters:
    ///   - minimumVersion: Inclusive lower version bound.
    ///   - maximumVersion: Inclusive upper version bound.
    /// - Returns: An iterator of valid `Java` instances whose versions fall within the range.
    func getJavas(from minimumVersion: Semver?, to maximumVersion: Semver? = nil) -> AnyIterator<
        Java
    > {
        let iterator = getJavas().makeIterator()
        return AnyIterator {
            while let java = iterator.next() {
                if let minimumVersion {
                    guard java.version >= minimumVersion else {
                        NSLog(
                            "\(java.path): Version \(java.version) has to be at least \(minimumVersion)."
                        )
                        continue
                    }
                }
                if let maximumVersion {
                    guard java.version <= maximumVersion else {
                        NSLog(
                            "\(java.path): Version \(java.version) is newer than allowed maximum of \(maximumVersion)."
                        )
                        continue
                    }
                }
                return java
            }
            return nil
        }
    }
}

// MARK: - Presets

extension JavaCandidatePathProvider where Self == SingleJavaCandidatePathProvider {
    /// Uses the `JAVA_HOME` environment variable as the Java candidate source.
    static var javaHome: JavaCandidatePathProvider {
        SingleJavaCandidatePathProvider(name: "$JAVA_HOME") {
            defaultShellEnvironment?["JAVA_HOME"]?.appending(pathComponent: "bin/java")
        }
    }

    /// Checks the legacy Apple JRE location.
    static var appleJRE: JavaCandidatePathProvider {
        SingleJavaCandidatePathProvider(name: "Apple JRE") { "/Library/Java/Home/bin/java" }
    }

    /// Checks the legacy Oracle browser plug-in JRE location.
    static var oracleJRE: JavaCandidatePathProvider {
        SingleJavaCandidatePathProvider(name: "Oracle JRE") {
            "/Library/Internet Plug-Ins/JavaAppletPlugin.plugin/Contents/Home/bin/java"
        }
    }
}

extension JavaCandidatePathProvider where Self == ListJavaCandidatePathProvider {
    /// Uses all `java` executables found on `PATH`.
    static var path: JavaCandidatePathProvider {
        ListJavaCandidatePathProvider(name: "$PATH") {
            defaultShell("type -ap java")?
                .trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "\n").map(
                    String.init
                )
                .sorted()
        }
    }

    /// Uses the macOS `/usr/libexec/java_home` helper to enumerate installed JDKs.
    static var libexecJavaHome: ListJavaCandidatePathProvider {
        ListJavaCandidatePathProvider(name: "/usr/libexec/java_home") {
            guard
                let output = defaultShell("/usr/libexec/java_home -X 2>/dev/null"),
                let data = output.data(using: .utf8),
                let plist = try? PropertyListSerialization.propertyList(
                    from: data,
                    options: [],
                    format: nil
                ),
                let entries = plist as? [[String: Any]]
            else { return [] }

            return
                entries
                .compactMap { $0["JVMHomePath"] as? String }
                .map { $0.appending(pathComponent: "bin/java") }
                .sorted()
        }
    }

}

extension JavaCandidatePathProvider where Self == InstallDirJavaCandidatePathProvider {
    /// Searches SDKMAN! Java installations from the default user installation directory.
    static var vanillaSdkman: JavaCandidatePathProvider {
        InstallDirJavaCandidatePathProvider(
            name: "SDKMAN! (vanilla)",
            path: FileManager.default.homeDirectoryForCurrentUser.path.appending(
                pathComponent: ".sdkman/candidates/java/"))
    }

    /// Searches SDKMAN! Java installations from the Homebrew-managed installation directory.
    static var brewSdkman: JavaCandidatePathProvider {
        InstallDirJavaCandidatePathProvider(
            name: "SDKMAN! (brew)", path: "/opt/homebrew/opt/SDKMAN-cli/libexec/candidates/java")
    }
}

// MARK: - Specific implementations

/// A provider that resolves exactly one optional Java candidate path.
struct SingleJavaCandidatePathProvider: JavaCandidatePathProvider {
    /// Human-readable name for the provider.
    let name: String

    /// Closure that returns the single candidate path.
    let getCandidatePath: () -> String?

    /// Returns the single candidate path, if available.
    ///
    /// - Returns: An iterator containing the single path, or `nil` when no candidate is configured.
    func getJavaCandidatePaths() -> AnyIterator<String>? {
        guard let path = getCandidatePath() else { return nil }
        return AnyIterator([path].makeIterator())
    }
}

/// A provider that resolves a list of optional Java candidate paths.
struct ListJavaCandidatePathProvider: JavaCandidatePathProvider {
    /// Human-readable name for the provider.
    let name: String

    /// Closure that returns candidate paths, including optional entries that will be dropped.
    let getCandidatePaths: () -> [String?]?

    /// Returns all non-`nil` candidate paths from the configured list.
    ///
    /// - Returns: An iterator of candidate paths, or an empty iterator when no candidates are available.
    func getJavaCandidatePaths() -> AnyIterator<String>? {
        return AnyIterator((getCandidatePaths() ?? []).compactMap { $0 }.makeIterator())
    }
}

/// A provider that scans a Java installation directory for versioned subdirectories.
struct InstallDirJavaCandidatePathProvider: JavaCandidatePathProvider {
    /// Human-readable name for the provider.
    let name: String

    /// The directory containing Java version subdirectories.
    let path: String

    /// Returns candidate Java executables discovered beneath the installation directory.
    ///
    /// - Returns: An iterator of `bin/java` paths, sorted by directory name, or `nil` if the base directory is missing.
    func getJavaCandidatePaths() -> AnyIterator<String>? {
        guard FileManager.default.fileExists(atPath: path) else {
            NSLog("Search directory '\(path)' does not exist")
            return nil
        }
        let versions: [String]
        do {
            versions = try FileManager.default.contentsOfDirectory(atPath: path)
        } catch {
            NSLog("Cannot search folder: \(error)")
            return nil
        }

        return AnyIterator(
            versions
                .sorted()
                .map { path.appending(pathComponent: $0).appending(pathComponent: "bin/java") }
                .makeIterator())
    }
}
