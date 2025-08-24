import Foundation

struct Recipe: Identifiable, Equatable {
    let id: String
    var title: String
    var description: String?
    var imageURL: String?
    var imagePath: String?
    var ownerId: String?
    var isPublic: Bool

    // Autor + tiempos
    var authorName: String?
    var authorPhotoURL: String?
    var createdAt: Date?
    var updatedAt: Date?
}
