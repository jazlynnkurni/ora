// swift-tools-version:5.10
import PackageDescription

// Vibe check in the notch: a borderless, see-through panel over the MacBook
// notch that hosts the vibe check page in a web view.
let package = Package(
    name: "VibeNotch",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "VibeNotch", path: "Sources/VibeNotch")
    ]
)
