//
//  Shell.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 26.05.26.
//

import Darwin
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

/// Replaces the current process with an executable using `execve()`.
///
/// This is functionally equivalent to the shell `exec` command. The current process
/// is replaced with the new executable; this call does not return on success.
///
/// Sets `CFProcessPath` in the environment to maintain the macOS app bundle context,
/// ensuring the launched process inherits the correct icon and name.
///
/// - Parameters:
///   - launchPath: Absolute path to the executable to run.
///   - arguments: Positional arguments passed to the executable (argv).
///   - workingDirectory: Optional current working directory for the new process.
///   - defaultEnv: When `true`, uses `defaultShellEnvironment` if available.
/// - Returns: Never returns on success; only returns on error with exit code `1`.
func shellOutputting(
    _ launchPath: String, _ arguments: [String], in workingDirectory: String? = nil,
    defaultEnv: Bool = false
) -> Int32 {
    // Change working directory if specified
    if let workingDirectory {
        if chdir(workingDirectory) != 0 {
            let errMsg = String(cString: strerror(errno))
            fputs("Failed to change directory to \(workingDirectory): \(errMsg)\n", stderr)
            return 1
        }
    }

    // Build argv: [launchPath, arg1, arg2, ..., NULL]
    var argv: [UnsafeMutablePointer<CChar>?] = []
    var argvOwnership: [UnsafeMutablePointer<CChar>] = []
    for arg in [launchPath] + arguments {
        let cString = arg.withCString { strdup($0)! }
        argv.append(cString)
        argvOwnership.append(cString)
    }
    argv.append(nil)
    defer { argvOwnership.forEach { free($0) } }

    // Build environment
    let env =
        defaultEnv
        ? (defaultShellEnvironment ?? ProcessInfo.processInfo.environment)
        : ProcessInfo.processInfo.environment
    var envp: [UnsafeMutablePointer<CChar>?] = []
    var envpOwnership: [UnsafeMutablePointer<CChar>] = []

    // Set CFProcessPath to maintain app bundle context (equivalent to bash's export CFProcessPath="$0")
    var envDict = env
    if let executablePath = Bundle.main.executablePath {
        envDict["CFProcessPath"] = executablePath
    }

    for (key, value) in envDict {
        let envStr = "\(key)=\(value)".withCString { strdup($0)! }
        envp.append(envStr)
        envpOwnership.append(envStr)
    }
    envp.append(nil)
    defer { envpOwnership.forEach { free($0) } }

    // Execute the new process (replaces current process)
    let _ = argv.withUnsafeMutableBufferPointer { argvBuffer in
        envp.withUnsafeMutableBufferPointer { envpBuffer in
            execve(launchPath, argvBuffer.baseAddress, envpBuffer.baseAddress)
        }
    }

    // If execve() returns, an error occurred
    let errMsg = String(cString: strerror(errno))
    fputs("Failed to exec \(launchPath): \(errMsg)\n", stderr)
    return 1
}
