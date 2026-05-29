//
//  String+expanding.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 22.05.26.
//

import Foundation

/// Helpers for expanding placeholder variables in strings.
extension String {
    /// Matches placeholders in the form `$VARNAME`.
    ///
    /// Variable names must start with an uppercase letter or underscore and then
    /// contain only uppercase letters, digits, or underscores.
    private static let VARIABLE_REGEX = try! NSRegularExpression(
        pattern: #"\$([A-Z_][A-Z0-9_]*)\b"#)

    /// Expands placeholders in the receiver using the provided variable map.
    ///
    /// Only placeholders that exist in `variables` are replaced; unknown
    /// placeholders are left unchanged.
    ///
    /// - Parameter variables: Mapping from variable name to replacement value.
    /// - Returns: A copy of the string with known placeholders expanded.
    public func expanding(variables: [String: String]) -> String {
        var result = self

        let matches = String.VARIABLE_REGEX.matches(
            in: self, range: NSRange(self.startIndex..., in: self))

        // Replace in reverse order to preserve string indices
        for match in matches.reversed() {
            guard let keyRange = Range(match.range(at: 1), in: result),
                let fullRange = Range(match.range(at: 0), in: result)
            else { continue }
            let key = String(result[keyRange])
            if let value = variables[key] {
                result.replaceSubrange(fullRange, with: value)
            }
        }

        return result
    }

    /// Expands placeholders using app defaults merged with process environment variables.
    ///
    /// Default variables currently include `APP_PACKAGE`, `APP_ROOT`, `JAVAROOT`,
    /// and `USER_HOME`. Defaults intentionally take precedence over environment
    /// values for compatibility with the existing stub behavior.
    ///
    /// - Returns: A copy of the string with placeholders expanded from the merged map.
    public func expandingVariables() -> String {
        let defaultVariables = [
            // this behaviour is from universalJavaApplicationStub.
            // I think that $APP_ROOT was intended to be the folder the .app is in but it is not.
            // I keep the same behavior for compatibility reasons.
            "APP_PACKAGE": Bundle.main.bundlePath,
            "APP_ROOT": Bundle.main.bundlePath,
            "JAVAROOT": "\(Bundle.main.bundlePath)/Contents/Resources/Java",
            "USER_HOME": NSHomeDirectory(),
        ]
        let envVariables = ProcessInfo.processInfo.environment
        // default variables take precedence over environment variables, as they are more specific to the app and less likely to cause unexpected behavior if used in the Info.plist.
        let allVariables = defaultVariables.merging(envVariables) { def, _ in def }
        return self.expanding(variables: allVariables)
    }

}
