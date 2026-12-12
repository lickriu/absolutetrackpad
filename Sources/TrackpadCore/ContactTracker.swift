import Foundation

public struct Contact: Equatable, Sendable {
    public var id: Int32
    public var position: Point
    public init(id: Int32, position: Point) { self.id = id; self.position = position }
}

public struct ContactTracker: Sendable {
    public private(set) var ownerID: Int32?
    // Usually one finger, at most 32. Reuse storage instead of building a
    // mapped array and a hash table on every hardware frame.
    private var previousIDs: [Int32] = []
    public init() {}

    public mutating func update(_ contacts: [Contact]) -> Contact? {
        guard !contacts.isEmpty else { reset(); return nil }
        let current = contacts.first { $0.id == ownerID }
        // A finger already down during ownership cannot become the next owner.
        let owner = current ?? contacts.first { !previousIDs.contains($0.id) }
        ownerID = owner?.id
        previousIDs.removeAll(keepingCapacity: true)
        for contact in contacts { previousIDs.append(contact.id) }
        return owner
    }

    public mutating func reset() { ownerID = nil; previousIDs.removeAll(keepingCapacity: true) }
}
