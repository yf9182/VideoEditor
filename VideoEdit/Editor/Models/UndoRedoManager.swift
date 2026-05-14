import Foundation

final class UndoRedoManager {
    private var undoStack: [Project] = []
    private var redoStack: [Project] = []
    private var currentProject: Project?
    private let maxHistoryCount: Int

    init(maxHistoryCount: Int = 50) {
        self.maxHistoryCount = maxHistoryCount
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    func captureInitialState(_ project: Project) {
        currentProject = project.deepCopy()
        undoStack.removeAll()
        redoStack.removeAll()
    }

    func beginOperation(with project: Project) {
        let snapshot = currentProject?.deepCopy() ?? project.deepCopy()
        undoStack.append(snapshot)
        if undoStack.count > maxHistoryCount {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
        currentProject = project.deepCopy()
    }

    func endOperation(with project: Project) {
        currentProject = project.deepCopy()
    }

    func undo() -> Project? {
        guard let current = currentProject, !undoStack.isEmpty else { return nil }
        if redoStack.count >= maxHistoryCount {
            redoStack.removeFirst()
        }
        redoStack.append(current.deepCopy())
        let previous = undoStack.removeLast()
        currentProject = previous.deepCopy()
        return previous.deepCopy()
    }

    func redo() -> Project? {
        guard let current = currentProject, !redoStack.isEmpty else { return nil }
        if undoStack.count >= maxHistoryCount {
            undoStack.removeFirst()
        }
        undoStack.append(current.deepCopy())
        let next = redoStack.removeLast()
        currentProject = next.deepCopy()
        return next.deepCopy()
    }

    func reset() {
        undoStack.removeAll()
        redoStack.removeAll()
        currentProject = nil
    }
}

