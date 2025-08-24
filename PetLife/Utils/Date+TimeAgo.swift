import Foundation

extension Date {
    func timeAgo() -> String {
        let sec = Int(Date().timeIntervalSince(self))
        if sec < 60 { return "ahora" }
        let min = sec / 60
        if min < 60 { return "\(min) min" }
        let h = min / 60
        if h < 24 { return "\(h) h" }
        let d = h / 24
        if d == 1 { return "ayer" }
        if d < 7 { return "\(d) d" }
        let w = d / 7
        if w < 5 { return "\(w) sem" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "es_PE") // ajusta si quieres
        df.dateStyle = .medium
        df.timeStyle = .short
        return df.string(from: self)
    }
}
