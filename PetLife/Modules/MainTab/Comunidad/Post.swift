import Foundation
import FirebaseFirestore

struct Post {
    let id: String
    let ownerId: String
    var authorName: String?
    var authorPhotoURL: String?
    var text: String?
    var imageURL: String?
    var imagePath: String?
    var isPublic: Bool
    var likeCount: Int
    var commentCount: Int
    var createdAt: Date?
    var updatedAt: Date?

    // Init usado para mapear desde Firestore
    init?(from dict: [String: Any], id: String) {
        guard let ownerId = dict["ownerId"] as? String else { return nil }
        self.id = id
        self.ownerId = ownerId
        self.authorName = dict["authorName"] as? String
        self.authorPhotoURL = dict["authorPhotoURL"] as? String
        self.text = dict["text"] as? String
        self.imageURL = dict["imageURL"] as? String
        self.imagePath = dict["imagePath"] as? String
        self.isPublic = (dict["isPublic"] as? Bool) ?? true
        self.likeCount = (dict["likeCount"] as? Int) ?? 0
        self.commentCount = (dict["commentCount"] as? Int) ?? 0
        if let ts = dict["createdAt"] as? Timestamp { self.createdAt = ts.dateValue() } else { self.createdAt = nil }
        if let ts = dict["updatedAt"] as? Timestamp { self.updatedAt = ts.dateValue() } else { self.updatedAt = nil }
    }

    // Diccionario para escribir en Firestore
    var asDict: [String: Any] {
        var d: [String: Any] = [
            "id": id,
            "ownerId": ownerId,
            "isPublic": isPublic,
            "likeCount": likeCount,
            "commentCount": commentCount,
            "createdAt": FieldValue.serverTimestamp()
        ]
        if let authorName { d["authorName"] = authorName }
        if let authorPhotoURL { d["authorPhotoURL"] = authorPhotoURL }
        if let text, !text.isEmpty { d["text"] = text }
        if let imageURL { d["imageURL"] = imageURL }
        if let imagePath { d["imagePath"] = imagePath }
        if updatedAt != nil { d["updatedAt"] = FieldValue.serverTimestamp() }
        return d
    }
}
