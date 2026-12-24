// swift-tools-version: 6.0
import PackageDescription

// โค้ดทุกอย่างที่ไม่ใช่หน้าจอ: คิดเงิน QR คุยกับเซิร์ฟเวอร์ และสถานะของแอป
let package = Package(
    name: "TripMateCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "TripMateCore", targets: ["TripMateCore"])],
    targets: [
        .target(name: "TripMateCore"),
        .testTarget(name: "TripMateCoreTests", dependencies: ["TripMateCore"]),
    ]
)
