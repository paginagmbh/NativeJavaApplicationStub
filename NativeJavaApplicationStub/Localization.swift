//
//  Localization.swift
//  NativeJavaApplicationStub
//
//  Created by Hans Schülein on 26.05.26.
//
//

import Foundation

/// Localized strings used by the application.
///
/// These are intentionally done in a simple struct instead of using .strings files to be included in the main binary.
struct Localization {
    /// Button text for confirming an alert.
    var okButtonText: String = "OK"
    /// Error message shown when the app fails to launch the Java process.
    var errorLaunchingAppName: String = "Error Launching \(appName ?? "App")."
    /// Error message shown when no suitable Java version is found.
    var noSuitableJava: String =
        "No suitable Java version found on your system!\nThis program requires Java %@."
    /// Button text for downloading Java.
    var javaDownload: String = "Download Java"

    // MARK: - Languages

    /// English fallback/localization.
    static let english = Localization()

    /// German localization.
    static let german = Localization(
        errorLaunchingAppName: "Fehler beim Starten von \(appName ?? "Anwendung").",
        noSuitableJava:
            "Es wurde keine passende Java-Version auf Ihrem System gefunden!\nDieses Programm benötigt Java %@.",
        javaDownload: "Java herunterladen"
    )

    /// French localization.
    static let french = Localization(
        errorLaunchingAppName: "ERREUR au lancement de \(appName ?? "App").",
        noSuitableJava:
            "La version de Java installée sur votre système ne convient pas.\nCe programme nécessite Java %@.",
        javaDownload: "Télécharger Java"
    )

    /// Simplified Chinese localization.
    static let chineseSimplified = Localization(
        errorLaunchingAppName: "无法启动 \(appName ?? "App").",
        noSuitableJava: "没有在系统中找到合适的Java版本！\n必须安装Java %@才能够使用该程序！",
        javaDownload: "下载 Java"
    )

    /// Spanish localization.
    static let spanish = Localization(
        errorLaunchingAppName: "ERROR iniciando \(appName ?? "App").",
        noSuitableJava:
            "¡No se encontró una versión de Java adecuada en su sistema!\nEste programa requiere Java %@.",
        javaDownload: "Descargar Java"
    )

    /// Brazilian Portuguese localization.
    static let brazilianPortuguese = Localization(
        errorLaunchingAppName: "ERRO iniciando \(appName ?? "App").",
        noSuitableJava:
            "Não foi encontrado uma versão Java compatível no seu sistema!\nEsta aplicação precisa do Java %@.",
        javaDownload: "Baixar Java"
    )

    // MARK: - Preferred

    /// Best matching localization for the current user locale.
    ///
    /// Matching is based on `Locale.preferredLanguages`, with language code matching for
    /// `en`, `de`, `fr`, `zh`, and `es`, plus an exact `pt-BR` match for Brazilian Portuguese.
    /// Falls back to English when no supported locale is found.
    static let preferred: Localization =
        Locale.preferredLanguages.compactMap { language in
            switch (language, language.split(separator: "-").first) {
            case (_, "en"): return english
            case (_, "de"): return german
            case (_, "fr"): return french
            case (_, "zh"): return chineseSimplified
            case (_, "es"): return spanish
            case ("pt-BR", _): return brazilianPortuguese
            default: return nil
            }
        }.first ?? english
}
