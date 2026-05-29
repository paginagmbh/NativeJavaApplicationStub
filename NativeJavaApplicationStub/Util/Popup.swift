//
//  Popup.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 26.05.26.
//

import AppKit

/// Utility for displaying modal alerts used by the application.
class Popup {
    /// Shows a modal popup alert.
    ///
    /// - Parameters:
    ///   - title: The primary alert title.
    ///   - message: Optional detail text shown below the title.
    ///   - style: The visual alert style.
    ///   - additionalButton: Optional secondary button title and action.
    public static func show(
        title: String, message: String? = nil, style: NSAlert.Style = .informational,
        additionalButton: (name: String, action: () -> Void)? = nil,
    ) {
        let alert = NSAlert()
        alert.messageText = title
        if let message = message {
            alert.informativeText = message
        }
        alert.alertStyle = style
        alert.addButton(withTitle: Localization.preferred.okButtonText)
        if let additionalButton {
            alert.addButton(withTitle: additionalButton.name)
        }

        let response = alert.runModal()
        if let additionalButton, response == .alertSecondButtonReturn {
            additionalButton.action()
        }
    }

    /// Shows a critical error popup.
    ///
    /// If both `message` and `error` are provided, the error description is appended
    /// to the message with a blank line separator.
    ///
    /// - Parameters:
    ///   - title: The primary alert title.
    ///   - message: Optional detail text shown below the title.
    ///   - error: Optional error whose localized description is included.
    ///   - additionalButton: Optional secondary button title and action.
    public static func error(
        title: String, message: String? = nil, error: Error? = nil,
        additionalButton: (name: String, action: () -> Void)? = nil,
    ) {
        let totalMessage: String?
        if let error {
            if let message {
                totalMessage = "\(message)\n\n\(error.localizedDescription)"
            } else {
                totalMessage = error.localizedDescription
            }
        } else {
            if let message {
                totalMessage = message
            } else {
                totalMessage = nil
            }
        }
        show(
            title: title, message: error == nil ? message : totalMessage, style: .critical,
            additionalButton: additionalButton)
    }

    /// Shows a warning popup.
    ///
    /// - Parameters:
    ///   - title: The primary alert title.
    ///   - message: Optional detail text shown below the title.
    ///   - additionalButton: Optional secondary button title and action.
    public static func warning(
        title: String, message: String? = nil,
        additionalButton: (name: String, action: () -> Void)? = nil,
    ) {
        show(
            title: title, message: message, style: .warning, additionalButton: additionalButton)
    }

    /// Shows an informational popup.
    ///
    /// - Parameters:
    ///   - title: The primary alert title.
    ///   - message: Optional detail text shown below the title.
    ///   - additionalButton: Optional secondary button title and action.
    public static func info(
        title: String, message: String? = nil,
        additionalButton: (name: String, action: () -> Void)? = nil,
    ) {
        show(
            title: title, message: message, style: .informational,
            additionalButton: additionalButton)
    }
}
