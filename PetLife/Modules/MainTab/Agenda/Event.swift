import Foundation

struct Event: Identifiable, Equatable {
    let id: String
    var title: String
    var date: Date
    var notes: String?                 // descripción

    var done: Bool
    var completedAt: Date?

    // Recordatorio -10m
    var preReminder10m: Bool
    var preNotificationId: String?     // id de la notificación -10m

    // Notificación principal
    var notificationId: String?

    // (opcionales, por si luego guardas ubicación)
    var latitude: Double?
    var longitude: Double?

    var createdAt: Date?
    var updatedAt: Date?
}
