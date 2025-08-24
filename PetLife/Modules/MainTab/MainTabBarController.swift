import UIKit

final class MainTabBarController: UITabBarController {
    var onLogout: (() -> Void)?   // ApplicationCoordinator setea esto

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTabs()

        // ✅ Tab bar opaco, fondo blanco
        let ap = UITabBarAppearance()
        ap.configureWithOpaqueBackground()
        ap.backgroundColor = .systemBackground
        tabBar.standardAppearance = ap
        if #available(iOS 15.0, *) {
            tabBar.scrollEdgeAppearance = ap
        }
        tabBar.isTranslucent = false
        tabBar.tintColor = .systemBlue
    }


    private func setupTabs() {
        let agenda = UINavigationController(rootViewController: AgendaViewController())
        agenda.tabBarItem = UITabBarItem(title: "Agenda", image: UIImage(systemName: "calendar"), selectedImage: nil)

        let recetas = UINavigationController(rootViewController: RecetasViewController())
        recetas.tabBarItem = UITabBarItem(title: "Recetas", image: UIImage(systemName: "fork.knife"), selectedImage: nil)

        let comunidad = UINavigationController(rootViewController: ComunidadViewController())
        comunidad.tabBarItem = UITabBarItem(title: "Comunidad", image: UIImage(systemName: "person.3"), selectedImage: nil)
        
        // Recetas
        let recetasVC = RecetasViewController()
        let recetasNav = UINavigationController(rootViewController: recetasVC)
        recetasNav.tabBarItem = UITabBarItem(title: "Recetas",
                                             image: UIImage(systemName: "book.fill"),
                                             selectedImage: UIImage(systemName: "book.fill"))

        let communityVC = ComunidadViewController()
        let communityNav = UINavigationController(rootViewController: communityVC)
        communityNav.tabBarItem = UITabBarItem(title: "Comunidad",
                                               image: UIImage(systemName: "person.3.fill"),
                                               selectedImage: UIImage(systemName: "person.3.fill"))

        
        viewControllers = [agenda, recetas, comunidad]
    }

    // Llamar desde cualquier VC (ej. botón "Salir" en Agenda)
    func performLogout() { onLogout?() }
}
