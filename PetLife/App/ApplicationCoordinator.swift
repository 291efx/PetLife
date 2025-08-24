import UIKit

final class ApplicationCoordinator {
    private let window: UIWindow

    init(window: UIWindow) { self.window = window }

    func start() {
        // 1) Pantalla inicial según sesión
        if AuthService.shared.isLoggedIn { showMainTab() } else { showLogin() }

        // 2) Escucha cambios de sesión (login/logout) y redirige
        AuthService.shared.startAuthStateListener { [weak self] isLoggedIn in
            guard let self else { return }
            if isLoggedIn { self.showMainTabIfNeeded() } else { self.showLoginIfNeeded() }
        }
    }

    private func setRoot(_ vc: UIViewController) {
        window.rootViewController = vc
        window.makeKeyAndVisible()
        UIView.transition(with: window, duration: 0.25,
                          options: .transitionCrossDissolve, animations: nil)
    }

    // MARK: - Flujos públicos
    func showLogin() {
        let login = LoginViewController()
        login.onLoginSuccess = { [weak self] in self?.showMainTab() }
        setRoot(login)
    }

    func showMainTab() {
        let tab = MainTabBarController()
        tab.onLogout = { [weak self] in
            AuthService.shared.logout { _ in
                self?.showLogin()
            }
        }
        setRoot(tab)
    }

    // MARK: - Idempotentes (evitan parpadeos si ya estás en esa raíz)
    private func showLoginIfNeeded() {
        guard !(window.rootViewController is LoginViewController) else { return }
        showLogin()
    }

    private func showMainTabIfNeeded() {
        guard !(window.rootViewController is MainTabBarController) else { return }
        showMainTab()
    }
}
