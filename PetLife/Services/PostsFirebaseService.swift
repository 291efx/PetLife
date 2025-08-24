import Foundation
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

final class PostsFirebaseService {
    static let shared = PostsFirebaseService(); private init() {}

    private let db = Firestore.firestore()
    private let storage = Storage.storage()

    private var publicCol: CollectionReference { db.collection("posts_public") }
    private func likeDoc(publicPostId: String, uid: String) -> DocumentReference {
        publicCol.document(publicPostId).collection("likes").document(uid)
    }
    private func commentsCol(publicPostId: String) -> CollectionReference {
        publicCol.document(publicPostId).collection("comments")
    }

    private func uid() throws -> String {
        guard let id = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "PostsService", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: "No autenticado"])
        }
        return id
    }

    // Crear post (público por defecto)
    func createPost(text: String?,
                    imageData: Data?,
                    isPublic: Bool = true,
                    progress: ((Double) -> Void)? = nil,
                    completion: @escaping (Result<Void, Error>) -> Void) {

        do {
            let u = try uid()
            let id = UUID().uuidString
            let filePath = "users/\(u)/posts/\(id).jpg"
            // ⬇️ USAR CORREO COMO NOMBRE DE AUTOR
            let authorName = Auth.auth().currentUser?.email ?? "Usuario"

            func writeDocs(imageURL: String?) {
                // Evitar nils en Firestore: usar NSNull() cuando no hay valor
                let imageURLValue: Any = imageURL ?? NSNull()
                let imagePathValue: Any = (imageURL == nil) ? NSNull() : filePath

                let common: [String: Any] = [
                    "id": id,
                    "ownerId": u,
                    "authorName": authorName,
                    "authorPhotoURL": Auth.auth().currentUser?.photoURL?.absoluteString ?? NSNull(),
                    "text": ((text?.isEmpty ?? true) ? NSNull() : (text ?? "")),
                    "imageURL": imageURLValue,
                    "imagePath": imagePathValue,
                    "isPublic": isPublic,
                    "likeCount": 0,
                    "commentCount": 0,
                    "createdAt": FieldValue.serverTimestamp()
                ]
                publicCol.document(id).setData(common) { err in
                    if let err = err { completion(.failure(err)) } else { completion(.success(())) }
                }
            }

            // Sin imagen
            guard let imageData else { writeDocs(imageURL: nil); return }

            let ref = storage.reference(withPath: filePath)
            let task = ref.putData(imageData, metadata: nil) { _, err in
                if let err = err { completion(.failure(err)); return }
                ref.downloadURL { url, err in
                    if let err = err { completion(.failure(err)); return }
                    writeDocs(imageURL: url?.absoluteString)
                }
            }
            task.observe(.progress) { snap in
                progress?(Double(snap.progress?.fractionCompleted ?? 0))
            }
        } catch { completion(.failure(error)) }
    }

    // Feed público (tiempo real)
    func listenPublicFeed(limit: Int = 100,
                          onChange: @escaping (Result<[Post], Error>) -> Void) -> ListenerRegistration {
        let q = publicCol.order(by: "createdAt", descending: true).limit(to: limit)
        return q.addSnapshotListener { snap, err in
            if let err = err { onChange(.failure(err)); return }
            let posts = (snap?.documents ?? []).compactMap { Post(from: $0.data(), id: $0.documentID) }
            onChange(.success(posts))
        }
    }

    // Likes
    func isLiked(publicPostId: String, completion: @escaping (Bool) -> Void) {
        guard let u = Auth.auth().currentUser?.uid else { completion(false); return }
        likeDoc(publicPostId: publicPostId, uid: u).getDocument { doc, _ in
            completion(doc?.exists == true)
        }
    }

    func setLiked(publicPostId: String, like: Bool, completion: ((Error?) -> Void)? = nil) {
        guard let u = Auth.auth().currentUser?.uid else {
            completion?(NSError(domain: "Posts", code: 401,
                                userInfo: [NSLocalizedDescriptionKey: "No autenticado"]))
            return
        }
        let likeRef = likeDoc(publicPostId: publicPostId, uid: u)
        let postRef = publicCol.document(publicPostId)
        let batch = db.batch()
        if like {
            batch.setData(["uid": u, "createdAt": FieldValue.serverTimestamp()], forDocument: likeRef)
            batch.updateData(["likeCount": FieldValue.increment(Int64(1))], forDocument: postRef)
        } else {
            batch.updateData(["likeCount": FieldValue.increment(Int64(-1))], forDocument: postRef)
        }
        batch.commit(completion: completion)
    }

    // Comentarios
    func addComment(publicPostId: String, text: String, completion: @escaping (Error?) -> Void) {
        guard let u = Auth.auth().currentUser?.uid else {
            completion(NSError(domain: "Posts", code: 401, userInfo: [NSLocalizedDescriptionKey: "No autenticado"]))
            return
        }
        // ⬇️ USAR CORREO COMO NOMBRE DE AUTOR EN COMENTARIOS
        let name = Auth.auth().currentUser?.email ?? "Usuario"
        let commentId = UUID().uuidString

        // Si tu Comment.asDict ya pone createdAt como serverTimestamp, puedes seguir usándolo.
        // Aquí te lo dejo explícito para evitar dudas:
        let commentData: [String: Any] = [
            "id": commentId,
            "postId": publicPostId,
            "authorId": u,
            "authorName": name,
            "text": text,
            "createdAt": FieldValue.serverTimestamp()
        ]

        let col = commentsCol(publicPostId: publicPostId)
        let postRef = publicCol.document(publicPostId)
        let batch = db.batch()
        batch.setData(commentData, forDocument: col.document(commentId))
        batch.updateData(["commentCount": FieldValue.increment(Int64(1))], forDocument: postRef)
        batch.commit(completion: completion)
    }

    func listenRecentComments(publicPostId: String, limit: Int = 2,
                              onChange: @escaping (Result<[Comment], Error>) -> Void) -> ListenerRegistration {
        let q = commentsCol(publicPostId: publicPostId)
            .order(by: "createdAt", descending: true)
            .limit(to: limit)
        return q.addSnapshotListener { snap, err in
            if let err = err { onChange(.failure(err)); return }
            let comments = (snap?.documents ?? [])
                .compactMap { Comment(from: $0.data(), id: $0.documentID, postId: publicPostId) }
            onChange(.success(comments.reversed()))
        }
    }

    // (Opcional) Backfill para posts antiguos: poner el correo como authorName
    func backfillMyPostsAuthorToEmail() {
        guard let u = Auth.auth().currentUser, let email = u.email else { return }
        publicCol.whereField("ownerId", isEqualTo: u.uid).getDocuments { snap, _ in
            snap?.documents.forEach { $0.reference.updateData(["authorName": email]) }
        }
    }
}
