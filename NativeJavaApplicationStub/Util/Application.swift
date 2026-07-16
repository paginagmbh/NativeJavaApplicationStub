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

/// The application name.
/// It is read from the Info.plist file, but might be nil if that is misconfigured.
public let appName: String? = resolvedAppName()
