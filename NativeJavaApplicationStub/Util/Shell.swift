//
//  Shell.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 26.05.26.
//

import Foundation

/// The shell executable used for shell-backed command execution.
///
/// Uses `$SHELL` when it resolves to an absolute executable path,
/// otherwise falls back to `/bin/zsh`.
private let SHELL: String = {
    let fallback = "/bin/zsh"
    let candidate = ProcessInfo.processInfo.environment["SHELL"] ?? fallback

    guard candidate.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: candidate) else {
        return fallback
    }

    return candidate
}()

/// Environment variables captured from a login shell.
///
/// The login-shell environment is useful for inheriting user profile setup
/// (for example PATH modifications from shell startup files).
/// Returns `nil` when the shell cannot be launched or returns no entries.
public let defaultShellEnvironment: [String: String]? = {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: SHELL)
    task.arguments = ["-l", "-c", "env -0"]

    let stdoutPipe = Pipe()
    task.standardOutput = stdoutPipe
    task.standardError = FileHandle.nullDevice

    let output: Data
    do {
        try task.run()
        // Drain stdout while the process is alive to avoid pipe backpressure deadlocks.
        output = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
    } catch {
        return nil
    }

    guard task.terminationStatus == 0 else {
        return nil
    }

    var environment: [String: String] = [:]
    for rawEntry in output.split(separator: 0) {
        let entry = String(decoding: rawEntry, as: UTF8.self)
        guard let separator = entry.firstIndex(of: "=") else {
            continue
        }
        let key = String(entry[..<separator])
        let value = String(entry[entry.index(after: separator)...])
        environment[key] = value
    }

    return environment.isEmpty ? nil : environment
}()

/// Runs an executable and returns combined stdout/stderr output as UTF-8.
///
/// - Parameters:
///   - launchPath: Absolute path to the executable to run.
///   - arguments: Positional arguments passed to the executable.
///   - workingDirectory: Optional current working directory for the child process.
///   - defaultEnv: When `true`, uses `defaultShellEnvironment` if available.
/// - Returns: Captured output as a string, or `nil` if process launch fails.
@discardableResult func shell(
    _ launchPath: String, _ arguments: String..., in workingDirectory: String? = nil,
    defaultEnv: Bool = false
) -> String? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: launchPath)
    task.arguments = arguments
    if let workingDirectory {
        task.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)
    }
    if defaultEnv {
        task.environment = defaultShellEnvironment ?? ProcessInfo.processInfo.environment
    }

    let stdoutPipe = Pipe()
    let stderrPipe = Pipe()
    task.standardOutput = stdoutPipe
    task.standardError = stderrPipe

    let lock = NSLock()
    var stdoutData = Data()
    var stderrData = Data()
    let drainGroup = DispatchGroup()
    drainGroup.enter()
    drainGroup.enter()

    stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
        let data = handle.availableData
        if data.isEmpty {
            handle.readabilityHandler = nil
            drainGroup.leave()
            return
        }
        lock.lock()
        stdoutData.append(data)
        lock.unlock()
    }

    stderrPipe.fileHandleForReading.readabilityHandler = { handle in
        let data = handle.availableData
        if data.isEmpty {
            handle.readabilityHandler = nil
            drainGroup.leave()
            return
        }
        lock.lock()
        stderrData.append(data)
        lock.unlock()
    }

    do {
        try task.run()
        task.waitUntilExit()
        drainGroup.wait()
    } catch {
        stdoutPipe.fileHandleForReading.readabilityHandler = nil
        stderrPipe.fileHandleForReading.readabilityHandler = nil
        return nil
    }

    return String(data: stdoutData + stderrData, encoding: .utf8)
}

/// Runs a command string through the configured shell.
///
/// - Parameters:
///   - command: Command string passed to `<shell> -l -c`.
///   - workingDirectory: Optional current working directory for the command.
/// - Returns: Captured output as a string, or `nil` if process launch fails.
@discardableResult func defaultShell(_ command: String, in workingDirectory: String? = nil)
    -> String?
{
    return shell(SHELL, "-l", "-c", command, in: workingDirectory)
}

/// Runs an executable and forwards stdout/stderr to the current process in real time.
///
/// This helper is intended for interactive or streaming output where buffered
/// post-processing is not needed.
///
/// - Parameters:
///   - launchPath: Absolute path to the executable to run.
///   - arguments: Positional arguments passed to the executable.
///   - workingDirectory: Optional current working directory for the child process.
///   - defaultEnv: When `true`, uses `defaultShellEnvironment` if available.
/// - Returns: The child process termination status, or `1` if launch fails.
func shellOutputting(
    _ launchPath: String, _ arguments: [String], in workingDirectory: String? = nil,
    defaultEnv: Bool = false
) -> Int32 {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: launchPath)
    task.arguments = arguments
    if let workingDirectory {
        task.currentDirectoryPath = workingDirectory
    }
    if defaultEnv {
        task.environment = defaultShellEnvironment ?? ProcessInfo.processInfo.environment
    }

    // Forward stdout in real time
    let stdoutPipe = Pipe()
    task.standardOutput = stdoutPipe
    let drainGroup = DispatchGroup()
    drainGroup.enter()
    drainGroup.enter()

    stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
        let data = handle.availableData
        if !data.isEmpty {
            FileHandle.standardOutput.write(data)
        } else {
            handle.readabilityHandler = nil
            drainGroup.leave()
        }
    }

    // Forward stderr in real time
    let stderrPipe = Pipe()
    task.standardError = stderrPipe
    stderrPipe.fileHandleForReading.readabilityHandler = { handle in
        let data = handle.availableData
        if !data.isEmpty {
            FileHandle.standardError.write(data)
        } else {
            handle.readabilityHandler = nil
            drainGroup.leave()
        }
    }

    do {
        try task.run()
        task.waitUntilExit()
        drainGroup.wait()
    } catch {
        fputs("Failed to run command: \(error)\n", stderr)
        stdoutPipe.fileHandleForReading.readabilityHandler = nil
        stderrPipe.fileHandleForReading.readabilityHandler = nil
        return 1
    }

    // Clean up handlers
    stdoutPipe.fileHandleForReading.readabilityHandler = nil
    stderrPipe.fileHandleForReading.readabilityHandler = nil

    return task.terminationStatus
}
