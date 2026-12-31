// swift-tools-version: 5.9
import PackageDescription

/// Tests for typing, Copy, the shortcut, remembered orb place, and Settings. The app itself is still built with build.sh.
let package = Package(
    name: "OrbsLogic",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "OrbsLogic", targets: ["OrbsLogic"]),
    ],
    targets: [
        .target(
            name: "OrbsLogic",
            path: "Sources",
            exclude: [
                "Assistant.swift", "Birds.swift", "CarryMode.swift", "Conversation.swift",
                "Engine.swift", "Listener.swift", "MenuBar.swift", "NaturalVoice.swift",
                "OrbController.swift", "OrbView.swift", "Outrein.swift", "PanelController.swift",
                "Setup.swift", "SettingsWindow.swift", "Speaker.swift", "Shortcut.swift", "ShortcutRecorder.swift",
                "Windows.swift", "main.swift",
            ],
            sources: ["PanelInput.swift", "ShortcutLogic.swift", "OrbPlace.swift", "Settings.swift"]
        ),
        .testTarget(
            name: "OrbsLogicTests",
            dependencies: ["OrbsLogic"],
            path: "Tests"
        ),
    ]
)
