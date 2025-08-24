import UIKit

final class ImageLoader {
    static let shared = ImageLoader()
    private init() {}

    private let cache = NSCache<NSString, UIImage>()
    private var tasks: [URL: URLSessionDataTask] = [:]
    private var waiters: [URL: [(UIImage?) -> Void]] = [:]

    func setImage(from urlString: String?, into imageView: UIImageView, placeholder: UIImage? = nil) {
        imageView.image = placeholder
        guard let s = urlString, let url = URL(string: s) else { return }

        // Track URL en el imageView para evitar “imagenes cruzadas” al reusar celdas
        objc_setAssociatedObject(imageView, &AssociatedKeys.currentURL, url, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)

        if let cached = cache.object(forKey: s as NSString) {
            imageView.image = cached
            return
        }

        // Si ya se está descargando, anexar callback
        if waiters[url] != nil {
            waiters[url]?.append { [weak imageView] img in
                guard let imageView = imageView else { return }
                if let current = objc_getAssociatedObject(imageView, &AssociatedKeys.currentURL) as? URL, current == url {
                    imageView.image = img
                }
            }
            return
        }

        waiters[url] = [ { [weak imageView] img in
            guard let imageView = imageView else { return }
            if let current = objc_getAssociatedObject(imageView, &AssociatedKeys.currentURL) as? URL, current == url {
                imageView.image = img
            }
        }]

        let task = URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self else { return }
            var image: UIImage? = nil
            if let data = data, let img = UIImage(data: data) {
                image = img
                self.cache.setObject(img, forKey: s as NSString)
            }
            DispatchQueue.main.async {
                self.waiters[url]?.forEach { $0(image) }
                self.waiters[url] = nil
                self.tasks[url] = nil
            }
        }
        tasks[url] = task
        task.resume()
    }

    func prefetch(urls: [URL]) {
        for url in urls {
            let key = url.absoluteString as NSString
            if cache.object(forKey: key) != nil { continue }
            if tasks[url] != nil { continue }
            let task = URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                guard let self = self else { return }
                if let data = data, let img = UIImage(data: data) {
                    self.cache.setObject(img, forKey: key)
                }
                self.tasks[url] = nil
            }
            tasks[url] = task
            task.resume()
        }
    }

    func cancelPrefetch(urls: [URL]) {
        for url in urls {
            tasks[url]?.cancel()
            tasks[url] = nil
            waiters[url] = nil
        }
    }

    private struct AssociatedKeys {
        static var currentURL = "ImageLoader_currentURL"
    }
}
