import Foundation
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

final class RecipesFirebaseService {
    static let shared = RecipesFirebaseService()
    private init() {}

    private let db = Firestore.firestore()
    private let storage = Storage.storage()

    // MARK: Helpers
    private func uid() throws -> String {
        guard let uid = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "RecipesService", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: "Usuario no autenticado"])
        }
        return uid
    }

    private func userRecipesCollection() throws -> CollectionReference {
        let uid = try uid()
        return db.collection("users").document(uid).collection("recipes")
    }

    private func storagePath(for id: String) throws -> String {
        let uid = try uid()
        return "users/\(uid)/recipes/\(id).jpg"
    }

    // MARK: Create
    func createRecipe(title: String,
                      description: String?,
                      imageData: Data?,
                      isPublic: Bool = false,
                      progress: ((Double) -> Void)? = nil,
                      completion: @escaping (Result<Recipe, Error>) -> Void) {

        do {
            let col = try userRecipesCollection()
            let id = UUID().uuidString
            let now = FieldValue.serverTimestamp()
            let owner = try uid()

            // Autor
            let user = Auth.auth().currentUser
            let authorName = user?.displayName ?? user?.email ?? "Anónimo"
            let authorPhoto = user?.photoURL?.absoluteString

            func writeDoc(imageURL: String?, imagePath: String?) {
                var data: [String: Any] = [
                    "id": id,
                    "title": title,
                    "ownerId": owner,
                    "isPublic": isPublic,
                    "authorName": authorName,
                    "authorPhotoURL": authorPhoto as Any,
                    "createdAt": now,
                    "updatedAt": now
                ]
                if let d = description, !d.isEmpty { data["description"] = d }
                if let imageURL { data["imageURL"] = imageURL }
                if let imagePath { data["imagePath"] = imagePath }

                col.document(id).setData(data) { err in
                    if let err = err { completion(.failure(err)); return }
                    completion(.success(
                        Recipe(id: id,
                               title: title,
                               description: description?.isEmpty == true ? nil : description,
                               imageURL: imageURL,
                               imagePath: imagePath,
                               ownerId: owner,
                               isPublic: isPublic,
                               authorName: authorName,
                               authorPhotoURL: authorPhoto,
                               createdAt: Date(),
                               updatedAt: Date())
                    ))
                }
            }

            guard let imageData = imageData else {
                writeDoc(imageURL: nil, imagePath: nil)
                return
            }

            let path = try storagePath(for: id)
            let ref = storage.reference(withPath: path)
            let meta = StorageMetadata(); meta.contentType = "image/jpeg"
            let task = ref.putData(imageData, metadata: meta) { _, error in
                if let error = error { completion(.failure(error)); return }
                ref.downloadURL { url, err in
                    if let err = err { completion(.failure(err)); return }
                    writeDoc(imageURL: url?.absoluteString, imagePath: path)
                }
            }
            task.observe(.progress) { snap in
                if let p = snap.progress { progress?(p.fractionCompleted) }
            }
        } catch {
            completion(.failure(error))
        }
    }

    // MARK: Listen (live)
    @discardableResult
    func listenMine(_ onChange: @escaping (Result<[Recipe], Error>) -> Void) -> ListenerRegistration? {
        do {
            let query = try userRecipesCollection().order(by: "createdAt", descending: true)
            return query.addSnapshotListener { [weak self] snap, error in
                if let error = error { onChange(.failure(error)); return }
                onChange(.success(self?.mapRecipes(from: snap) ?? []))
            }
        } catch { onChange(.failure(error)); return nil }
    }

    @discardableResult
    func listenPublic(_ onChange: @escaping (Result<[Recipe], Error>) -> Void) -> ListenerRegistration? {
        var active: ListenerRegistration?

        let preferred = db.collectionGroup("recipes")
            .whereField("isPublic", isEqualTo: true)
            .order(by: "createdAt", descending: true)

        active = preferred.addSnapshotListener { [weak self] snap, error in
            if let ns = error as NSError? {
                if ns.domain == FirestoreErrorDomain,
                   ns.code == FirestoreErrorCode.failedPrecondition.rawValue {
                    active?.remove()
                    let fallback = self?.db.collectionGroup("recipes")
                        .whereField("isPublic", isEqualTo: true)
                    active = fallback?.addSnapshotListener { snap2, err2 in
                        if let err2 = err2 { onChange(.failure(err2)); return }
                        var arr = self?.mapRecipes(from: snap2) ?? []
                        arr.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
                        onChange(.success(arr))
                    }
                    return
                }
                onChange(.failure(ns)); return
            }
            onChange(.success(self?.mapRecipes(from: snap) ?? []))
        }
        return active
    }

    // MARK: Fetch (one-shot)
    func fetchMine(completion: @escaping (Result<[Recipe], Error>) -> Void) {
        do {
            try userRecipesCollection()
                .order(by: "createdAt", descending: true)
                .getDocuments { [weak self] (snap: QuerySnapshot?, err: Error?) in
                    if let err = err { completion(.failure(err)); return }
                    completion(.success(self?.mapRecipes(from: snap) ?? []))
                }
        } catch { completion(.failure(error)) }
    }

    func fetchPublic(completion: @escaping (Result<[Recipe], Error>) -> Void) {
        let q = db.collectionGroup("recipes")
            .whereField("isPublic", isEqualTo: true)
            .order(by: "createdAt", descending: true)

        q.getDocuments { [weak self] (snap: QuerySnapshot?, error: Error?) in
            if let ns = error as NSError? {
                if ns.domain == FirestoreErrorDomain,
                   ns.code == FirestoreErrorCode.failedPrecondition.rawValue {
                    self?.db.collectionGroup("recipes")
                        .whereField("isPublic", isEqualTo: true)
                        .getDocuments { (snap2: QuerySnapshot?, err2: Error?) in
                            if let err2 = err2 { completion(.failure(err2)); return }
                            var arr = self?.mapRecipes(from: snap2) ?? []
                            arr.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
                            completion(.success(arr))
                        }
                    return
                }
                completion(.failure(ns)); return
            }
            completion(.success(self?.mapRecipes(from: snap) ?? []))
        }
    }

    // MARK: Pagination (Publicaciones)
    func fetchPublicPage(limit: Int = 20,
                         startAfter last: DocumentSnapshot?,
                         completion: @escaping (Result<([Recipe], DocumentSnapshot?), Error>) -> Void) {
        var q: Query = db.collectionGroup("recipes")
            .whereField("isPublic", isEqualTo: true)
            .order(by: "createdAt", descending: true)
            .limit(to: limit)

        if let last = last { q = q.start(afterDocument: last) }

        q.getDocuments { [weak self] snap, error in
            if let error = error { completion(.failure(error)); return }
            let recipes = self?.mapRecipes(from: snap) ?? []
            let lastDoc = snap?.documents.last
            completion(.success((recipes, lastDoc)))
        }
    }

    // MARK: Update / Delete
    func setPublic(recipeId: String, isPublic: Bool, completion: @escaping (Error?) -> Void) {
        do {
            try userRecipesCollection().document(recipeId).updateData([
                "isPublic": isPublic,
                "updatedAt": FieldValue.serverTimestamp()
            ], completion: completion)
        } catch { completion(error) }
    }

    func updateRecipe(_ recipe: Recipe,
                      newTitle: String,
                      newDescription: String?,
                      newImageData: Data?,
                      progress: ((Double) -> Void)? = nil,
                      completion: @escaping (Error?) -> Void) {
        do {
            let refDoc = try userRecipesCollection().document(recipe.id)
            let now = FieldValue.serverTimestamp()

            func commit(imageURL: String?, imagePath: String?) {
                var data: [String: Any] = ["title": newTitle, "updatedAt": now]
                if let d = newDescription, !d.isEmpty { data["description"] = d }
                else { data["description"] = FieldValue.delete() }
                if let imageURL { data["imageURL"] = imageURL }
                if let imagePath { data["imagePath"] = imagePath }
                refDoc.updateData(data, completion: completion)
            }

            guard let newImageData = newImageData else { commit(imageURL: nil, imagePath: nil); return }

            let newPath = try storagePath(for: recipe.id)
            let imgRef = storage.reference(withPath: newPath)
            let meta = StorageMetadata(); meta.contentType = "image/jpeg"

            let task = imgRef.putData(newImageData, metadata: meta) { _, error in
                if let error = error { completion(error); return }
                imgRef.downloadURL { url, err in
                    if let err = err { completion(err); return }
                    if let oldPath = recipe.imagePath, oldPath != newPath {
                        self.storage.reference(withPath: oldPath).delete(completion: nil)
                    }
                    commit(imageURL: url?.absoluteString, imagePath: newPath)
                }
            }
            task.observe(.progress) { snap in
                if let p = snap.progress { progress?(p.fractionCompleted) }
            }
        } catch { completion(error) }
    }

    func deleteRecipe(_ recipe: Recipe, completion: ((Error?) -> Void)? = nil) {
        do {
            try userRecipesCollection().document(recipe.id).delete { err in
                if let err = err { completion?(err); return }
                if let path = recipe.imagePath {
                    self.storage.reference(withPath: path).delete(completion: nil)
                }
                completion?(nil)
            }
        } catch { completion?(error) }
    }

    // Guardar copia de pública
    func saveCopyOfPublicRecipe(_ recipe: Recipe,
                                completion: @escaping (Result<Recipe, Error>) -> Void) {
        let title = recipe.title
        let description = recipe.description

        guard let urlString = recipe.imageURL, let url = URL(string: urlString) else {
            self.createRecipe(title: title, description: description, imageData: nil,
                              isPublic: false, progress: nil, completion: completion)
            return
        }

        URLSession.shared.dataTask(with: url) { data, _, _ in
            self.createRecipe(title: title, description: description, imageData: data,
                              isPublic: false, progress: nil, completion: completion)
        }.resume()
    }

    // MARK: Mapper
    private func mapRecipes(from snap: QuerySnapshot?) -> [Recipe] {
        guard let docs = snap?.documents else { return [] }
        return docs.compactMap { doc in
            let d = doc.data()
            let createdAt: Date? = (d["createdAt"] as? Timestamp)?.dateValue()
            let updatedAt: Date? = (d["updatedAt"] as? Timestamp)?.dateValue()

            return Recipe(
                id: (d["id"] as? String) ?? doc.documentID,
                title: d["title"] as? String ?? "(Sin título)",
                description: d["description"] as? String,
                imageURL: d["imageURL"] as? String,
                imagePath: d["imagePath"] as? String,
                ownerId: d["ownerId"] as? String,
                isPublic: d["isPublic"] as? Bool ?? false,
                authorName: d["authorName"] as? String,
                authorPhotoURL: d["authorPhotoURL"] as? String,
                createdAt: createdAt,
                updatedAt: updatedAt
            )
        }
    }
}
