//
//  String+appendingPathComponent.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 28.05.26.
//

/// Path-building helpers for `String` values.
extension String {
    /// Returns a new string by appending `pathComponent` with exactly one `/`
    /// separator between the receiver and the component.
    ///
    /// If the receiver already ends in `/`, the component is appended directly.
    /// Otherwise, a `/` is inserted before the component.
    ///
    /// - Parameter pathComponent: The path segment to append.
    /// - Returns: A string containing the receiver and the appended component.
    func appending(pathComponent: String) -> String {
        if hasSuffix("/") {
            return self + pathComponent
        } else {
            return self + "/" + pathComponent
        }
    }
}
