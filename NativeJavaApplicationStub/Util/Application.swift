//
//  Application.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 29.05.26.
//

import Foundation

/// Resolves the display name shown to users.
///
/// Prefers `CFBundleDisplayName` and falls back to `CFBundleName`.
func resolvedAppName(in bundle: Bundle = .main) -> String? {
    let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)?
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if let displayName, !displayName.isEmpty {
        return displayName
    }

    let bundleName = (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)?
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if let bundleName, !bundleName.isEmpty {
        return bundleName
    }

    return nil
}

/// Resolves the app icon file name from Info.plist.
///
/// Returns `nil` when missing/blank and ensures the filename ends with `.icns`.
func resolvedAppIconFileName(in bundle: Bundle = .main) -> String? {
    return (bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .flatMap {
            guard !$0.isEmpty else {
                return nil
            }
            return $0.lowercased().hasSuffix(".icns") ? $0 : $0 + ".icns"
        }
}

/// The application name.
/// It is read from the Info.plist file, but might be nil if that is misconfigured.
public let appName: String? = resolvedAppName()

/// The file name of the app icon.
/// It is read from the Info.plist file, but might be nil if that is misconfigured.
/// Assumes that the icon file is in .icns format, as is usual for macOS apps. If the file name
/// does not end with .icns, it is added automatically.
/// This file is expected to be in the Resources folder of the app bundle, as is usual for macOS apps.
public let appIconFileName: String? =
    resolvedAppIconFileName()
