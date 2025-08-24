import UIKit

extension UIImage {
    /// Devuelve JPEG redimensionado manteniendo aspecto.
    func resizedData(maxWidth: CGFloat = 900, quality: CGFloat = 0.8) -> Data? {
        guard max(size.width, size.height) > maxWidth else {
            return jpegData(compressionQuality: quality)
        }
        let scale = maxWidth / max(size.width, size.height)
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        UIGraphicsBeginImageContextWithOptions(newSize, true, 1.0)
        draw(in: CGRect(origin: .zero, size: newSize))
        let out = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return out?.jpegData(compressionQuality: quality)
    }
}
