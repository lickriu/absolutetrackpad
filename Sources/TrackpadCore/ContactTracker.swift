import Foundation

public struct Contact: Equatable, Sendable {
    public var id: Int32
    public var position: Point
    public init(id: Int32, position: Point) { self.id = id; self.position = position }
}

public struct ContactTracker: Sendable {
    public private(set) var ownerID: Int32?
    private var previousIDs: Set<Int32> = []
    public init() {}

    public mutating func update(_ contacts: [Contact]) -> Contact? {
        let ids = Set(contacts.map(\.id))
        defer { previousIDs = ids }
        if let ownerID {
            if let owner = contacts.first(where: { $0.id == ownerID }) { return owner }
            self.ownerID = nil
        }
        // A finger already down during ownership cannot become the next owner.
        let fresh = contacts.first { !previousIDs.contains($0.id) }
        ownerID = fresh?.id
        return fresh
    }

    public mutating func reset() { ownerID = nil; previousIDs.removeAll() }
}
