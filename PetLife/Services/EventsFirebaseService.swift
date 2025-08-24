import Foundation
import FirebaseAuth
import FirebaseFirestore

final class EventsFirebaseService {
    static let shared = EventsFirebaseService()
    private init() {}
    private let db = Firestore.firestore()

    private func userEventsCollection() throws -> CollectionReference {
        guard let uid = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "EventsFirebaseService", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: "Usuario no autenticado"])
        }
        return db.collection("users").document(uid).collection("events")
    }

    // CREATE
    func createEvent(title: String,
                     date: Date,
                     notes: String?,
                     preReminder10m: Bool,
                     completion: @escaping (Result<Event, Error>) -> Void) {
        do {
            let col = try userEventsCollection()
            let id = UUID().uuidString
            var data: [String: Any] = [
                "id": id,
                "title": title,
                "date": Timestamp(date: date),
                "done": false,
                "preReminder10m": preReminder10m,
                "createdAt": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp()
            ]
            if let notes, !notes.isEmpty { data["notes"] = notes }
            col.document(id).setData(data) { err in
                if let err = err { completion(.failure(err)); return }
                completion(.success(Event(id: id, title: title, date: date, notes: notes?.isEmpty == true ? nil : notes,
                                          done: false, completedAt: nil,
                                          preReminder10m: preReminder10m,
                                          preNotificationId: nil,
                                          notificationId: nil,
                                          latitude: nil, longitude: nil,
                                          createdAt: Date(), updatedAt: Date())))
            }
        } catch { completion(.failure(error)) }
    }

    // LISTEN realtime
    @discardableResult
    func listenAll(_ onChange: @escaping (Result<[Event], Error>) -> Void) -> ListenerRegistration? {
        do {
            let col = try userEventsCollection()
            return col.order(by: "date", descending: false)
                .addSnapshotListener { snap, error in
                    if let error { onChange(.failure(error)); return }
                    let items: [Event] = snap?.documents.compactMap { doc in
                        let d = doc.data()
                        let id = (d["id"] as? String) ?? doc.documentID
                        let title = d["title"] as? String ?? "(Sin título)"
                        let date = (d["date"] as? Timestamp)?.dateValue() ?? Date()
                        let notes = d["notes"] as? String
                        let done = d["done"] as? Bool ?? false
                        let completedAt = (d["completedAt"] as? Timestamp)?.dateValue()
                        let notifId = d["notificationId"] as? String
                        let pre10 = d["preReminder10m"] as? Bool ?? false
                        let preId = d["preNotificationId"] as? String
                        return Event(id: id, title: title, date: date, notes: notes,
                                     done: done, completedAt: completedAt,
                                     preReminder10m: pre10,
                                     preNotificationId: preId,
                                     notificationId: notifId,
                                     latitude: nil, longitude: nil,
                                     createdAt: nil, updatedAt: nil)
                    } ?? []
                    onChange(.success(items))
                }
        } catch {
            onChange(.failure(error)); return nil
        }
    }

    // UPDATE básico
    func updateEvent(_ e: Event, completion: ((Error?) -> Void)? = nil) {
        do {
            var data: [String: Any] = [
                "title": e.title,
                "date": Timestamp(date: e.date),
                "preReminder10m": e.preReminder10m,
                "updatedAt": FieldValue.serverTimestamp()
            ]
            if let notes = e.notes, !notes.isEmpty { data["notes"] = notes }
            else { data["notes"] = FieldValue.delete() }
            try userEventsCollection().document(e.id).updateData(data, completion: completion)
        } catch { completion?(error) }
    }

    // TOGGLE done
    func toggleDone(eventId: String, done: Bool, completion: ((Error?) -> Void)? = nil) {
        do {
            var data: [String: Any] = ["done": done, "updatedAt": FieldValue.serverTimestamp()]
            data["completedAt"] = done ? FieldValue.serverTimestamp() : FieldValue.delete()
            try userEventsCollection().document(eventId).updateData(data, completion: completion)
        } catch { completion?(error) }
    }

    // Guardar IDs de notificaciones
    func setNotificationIds(eventId: String, mainId: String?, preId: String?, completion: ((Error?) -> Void)? = nil) {
        do {
            var data: [String: Any] = ["updatedAt": FieldValue.serverTimestamp()]
            data["notificationId"] = mainId as Any
            data["preNotificationId"] = preId as Any
            try userEventsCollection().document(eventId).updateData(data, completion: completion)
        } catch { completion?(error) }
    }

    // Reprogramar
    func reschedule(eventId: String, newDate: Date, mainId: String?, preId: String?, completion: ((Error?) -> Void)? = nil) {
        do {
            var data: [String: Any] = [
                "date": Timestamp(date: newDate),
                "updatedAt": FieldValue.serverTimestamp()
            ]
            data["notificationId"] = mainId as Any
            data["preNotificationId"] = preId as Any
            try userEventsCollection().document(eventId).updateData(data, completion: completion)
        } catch { completion?(error) }
    }

    // DELETE
    func deleteEvent(id: String, completion: ((Error?) -> Void)? = nil) {
        do { try userEventsCollection().document(id).delete(completion: completion) }
        catch { completion?(error) }
    }
}
