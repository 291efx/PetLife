import UIKit

enum AppGradient {
    static let colors: [CGColor] = [
        UIColor.systemOrange.cgColor,
        UIColor.systemPink.cgColor
    ]
}

extension UIViewController {
    func addAppGradientBackground() -> CAGradientLayer {
        let g = CAGradientLayer()
        g.colors = AppGradient.colors
        g.startPoint = CGPoint(x: 0, y: 0)
        g.endPoint   = CGPoint(x: 1, y: 1)
        g.frame = view.bounds
        view.layer.insertSublayer(g, at: 0)
        return g
    }
}
