import Foundation

struct LibraryPackSummary: Equatable, Identifiable, Sendable {
  var id: String { latest.packID }

  let latest: LearningPack
  let document: LearningPackDocument
  let activeUnits: [LearningPackUnitDocument]
  let revisions: [LearningPack]
  let unitCount: Int
  let itemCount: Int
  let evidenceCount: Int
  let sourceCount: Int

  var state: LibraryLearningState {
    latest.libraryState ?? .new
  }
}

enum LearningPackImportNotice: Equatable, Identifiable, Sendable {
  case imported(title: String, revision: Int)
  case duplicate(title: String, revision: Int)
  case failed(LearningPackImportIssue)

  var id: String {
    switch self {
    case .imported(let title, let revision):
      "imported|\(title)|\(revision)"
    case .duplicate(let title, let revision):
      "duplicate|\(title)|\(revision)"
    case .failed(let issue):
      "failed|\(issue.code.rawValue)|\(issue.path)|\(issue.detail)"
    }
  }
}
