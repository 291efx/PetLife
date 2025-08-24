import Foundation
import FirebaseFirestore

struct Comment {
    let id: String
    let postId: String
    let authorId: String
    let authorName: String?
    let text: String
    let createdAt: Date?

    // Init usado al leer desde Firestore
    init?(from dict: [String: Any], id: String, postId: String) {
        guard let authorId = dict["authorId"] as? String,
              let text = dict["text"] as? String else { return nil }
        self.id = id
        self.postId = postId
        self.authorId = authorId
        self.authorName = dict["authorName"] as? String
        self.text = text
        if let ts = dict["createdAt"] as? Timestamp {
            self.createdAt = ts.dateValue()
        } else {
            self.createdAt = nil
        }
    }

    // ✅ Nuevo init: el que llama PostsFirebaseService
    init(id: String, postId: String, authorId: String, authorName: String?, text: String, createdAt: Date?) {
        self.id = id
        self.postId = postId
        self.authorId = authorId
        self.authorName = authorName
        self.text = text
        self.createdAt = createdAt
    }

    var asDict: [String: Any] {
        [
            "authorId": authorId,
            "authorName": authorName as Any,
            "text": text,
            "createdAt": FieldValue.serverTimestamp()
        ]
    }
}
