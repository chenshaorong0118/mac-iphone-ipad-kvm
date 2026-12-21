// SPDX-License-Identifier: AGPL-3.0-or-later
import Foundation
import CoreGraphics

struct Finger: Equatable {
    let id: Int
    let x: Int
    let y: Int
    init(_ id: Int, _ x: CGFloat, _ y: CGFloat) {
        self.id = id
        func unit(_ a: CGFloat) -> Int { Int((min(1, max(0, a)) * 10000).rounded()) }
        self.x = unit(x)
        self.y = unit(y)
    }
}

func snapshot(_ fingers: [Finger]) -> String {
    if fingers.isEmpty { return "lift" }
    return "mt " + fingers.sorted { $0.id < $1.id }.map { "\($0.id) \($0.x) \($0.y)" }.joined(separator: " ")
}

struct Slots<Key: Hashable> {
    var ids: [Key:Int] = [:]
    mutating func update(_ live: [Key]) -> Bool {
        guard live.count <= 5 else { ids.removeAll(); return false }
        ids = ids.filter { live.contains($0.key) }
        for key in live where ids[key] == nil {
            let id = (0..<5).first { !ids.values.contains($0) }
            ids[key] = id
        }
        return true
    }
}

func appKitRect(_ r: CGRect, top: CGFloat) -> CGRect {
    CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
}

func calibration(_ a: CGPoint, _ b: CGPoint, size: CGSize) -> CGRect? {
    guard b.x - a.x >= 80, b.y - a.y >= 80, a.x >= 0, a.y >= 0,
          b.x <= size.width, b.y <= size.height else { return nil }
    return CGRect(x: a.x / size.width, y: a.y / size.height,
                  width: (b.x - a.x) / size.width, height: (b.y - a.y) / size.height)
}

func insetFrame(_ bounds: CGRect, _ crop: CGRect) -> CGRect {
    CGRect(x: bounds.minX + bounds.width * crop.minX, y: bounds.minY + bounds.height * crop.minY,
           width: bounds.width * crop.width, height: bounds.height * crop.height)
}

struct Target: Equatable {
    let pid: Int32
    let id: UInt32
    let rect: CGRect
    func matches(_ other: Target) -> Bool { pid == other.pid && id == other.id }
}

struct Pending {
    let cmd: String
    let ids: [Int]?
    let created = ProcessInfo.processInfo.systemUptime
}

struct Buffer {
    var items: [Pending] = []
    mutating func put(_ item: Pending) -> Bool {
        // Keep down/up transitions. Only overwrite intermediate movement.
        if let ids = item.ids, items.count >= 2, items.last?.ids == ids,
           items[items.count - 2].ids == ids { items.removeLast() }
        guard items.count < 10 else { return false }
        items.append(item)
        return true
    }
}
