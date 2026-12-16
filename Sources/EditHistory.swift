import AppKit

// All geometry is in canvas coordinates. A crop and its annotations must travel together.
struct EditSnapshot: Equatable {
  var selection: CGRect
  var marks: [Mark]
}

struct EditHistory {
  private var past: [EditSnapshot] = []
  private var future: [EditSnapshot] = []
  private var pending: EditSnapshot?
  private let limit = 100

  var canUndo: Bool { !past.isEmpty }
  var canRedo: Bool { !future.isEmpty }

  mutating func begin(_ state: EditSnapshot) {
    pending = state
  }

  mutating func cancel() -> EditSnapshot? {
    defer { pending = nil }
    return pending
  }

  mutating func commit(_ state: EditSnapshot) {
    guard let previous = cancel(), previous != state else { return }
    past.append(previous)
    if past.count > limit { past.removeFirst() }
    future.removeAll(keepingCapacity: true)
  }

  mutating func undo(_ state: EditSnapshot) -> EditSnapshot? {
    guard let previous = past.popLast() else { return nil }
    future.append(state)
    return previous
  }

  mutating func redo(_ state: EditSnapshot) -> EditSnapshot? {
    guard let next = future.popLast() else { return nil }
    past.append(state)
    return next
  }
}
